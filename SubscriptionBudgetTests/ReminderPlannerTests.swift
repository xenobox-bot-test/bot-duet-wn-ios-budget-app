import SwiftData
import UserNotifications
import XCTest
@testable import SubscriptionBudget

@MainActor
final class ReminderPlannerTests: XCTestCase {
    private var calendar: Calendar!
    private var planner: ReminderPlanner {
        ReminderPlanner(calendar: calendar, locale: Locale(identifier: "ko_KR"))
    }

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testMonthEndPaymentsAreCountedBackFromTheRealDay() throws {
        let source = try source(.threeDaysBefore, start: (2027, 12, 31))
        let reminders = planner.reminders(for: [source], after: try date(2028, 1, 1))
        XCTAssertEqual(
            reminders.prefix(4).map(\.fireAt),
            [
                try date(2028, 1, 28, hour: 9),
                try date(2028, 2, 26, hour: 9),
                try date(2028, 3, 28, hour: 9),
                try date(2028, 4, 27, hour: 9)
            ]
        )
    }

    func testLeapDayYearlyPaymentMovesWithTheYear() throws {
        let source = try source(.oneWeekBefore, start: (2024, 2, 29), cycle: .yearly)
        XCTAssertEqual(
            planner.reminders(for: [source], after: try date(2026, 6, 1)).map(\.fireAt),
            [try date(2027, 2, 21, hour: 9)]
        )
        XCTAssertEqual(
            planner.reminders(for: [source], after: try date(2027, 6, 1)).map(\.fireAt),
            [try date(2028, 2, 22, hour: 9)]
        )
    }

    func testReminderCrossesIntoThePreviousMonth() throws {
        let source = try source(.oneDayBefore, start: (2026, 12, 1))
        XCTAssertEqual(
            planner.reminders(for: [source], after: try date(2026, 12, 25)).first?.fireAt,
            try date(2026, 12, 31, hour: 9)
        )
    }

    func testPassedTimeWaitsForTheNextPayment() throws {
        let source = try source(.sameDay, start: (2026, 11, 25))
        XCTAssertEqual(
            planner.reminders(for: [source], after: try date(2026, 12, 25, hour: 8)).first?.fireAt,
            try date(2026, 12, 25, hour: 9)
        )
        XCTAssertEqual(
            planner.reminders(for: [source], after: try date(2026, 12, 25, hour: 9)).first?.fireAt,
            try date(2027, 1, 25, hour: 9)
        )
    }

    func testChosenTimeIsUsedForEveryReminder() throws {
        let source = try source(.oneDayBefore, start: (2026, 12, 31))
        var evening = planner
        evening.minutes = 20 * 60 + 30
        let now = try date(2026, 12, 30, hour: 10)
        XCTAssertEqual(
            evening.reminders(for: [source], after: now).prefix(2).map(\.fireAt),
            [
                try date(2026, 12, 30, hour: 20).addingTimeInterval(30 * 60),
                try date(2027, 1, 30, hour: 20).addingTimeInterval(30 * 60)
            ]
        )
        XCTAssertEqual(planner.reminders(for: [source], after: now).first?.fireAt, try date(2027, 1, 30, hour: 9))
        XCTAssertEqual(
            evening.reminders(for: [source], after: now).dropFirst().first?.identifier,
            planner.reminders(for: [source], after: now).first?.identifier
        )
        evening.minutes = 24 * 60
        XCTAssertEqual(
            evening.reminders(for: [source], after: now), planner.reminders(for: [source], after: now)
        )
    }

    func testOnlyTheSoonestRemindersFitTheSystemLimit() throws {
        let sources = try (1...28).map { try source(.sameDay, start: (2026, 11, $0)) }
        let now = try date(2026, 12, 1)
        let reminders = planner.reminders(for: sources, after: now)
        let everything = planner.reminders(for: sources, after: now, limit: .max)

        XCTAssertGreaterThan(everything.count, 300)
        XCTAssertEqual(reminders.count, 64)
        XCTAssertEqual(reminders, Array(everything.prefix(64)))
        XCTAssertEqual(Set(everything.map(\.identifier)).count, everything.count)
        XCTAssertEqual(reminders.map(\.fireAt), reminders.map(\.fireAt).sorted())
    }

    func testTextNamesTheSubscriptionTheDayAndTheAmount() throws {
        let now = try date(2026, 12, 1)
        let texts = try ReminderTiming.allCases.map { timing in
            let source = try source(timing, start: (2026, 11, 28))
            return try XCTUnwrap(planner.reminders(for: [source], after: now).first)
        }
        XCTAssertEqual(Set(texts.map(\.title)), ["Music"])
        XCTAssertEqual(
            texts.map(\.body),
            [
                "오늘(12월 28일) ₩10,900 결제돼요.",
                "내일(12월 28일) ₩10,900 결제돼요.",
                "3일 뒤(12월 28일) ₩10,900 결제돼요.",
                "7일 뒤(12월 28일) ₩10,900 결제돼요."
            ]
        )
        var discreet = planner
        discreet.showsAmounts = false
        let sameDay = try source(.sameDay, start: (2026, 11, 28))
        XCTAssertEqual(
            discreet.reminders(for: [sameDay], after: now).first?.body, "오늘(12월 28일) 결제돼요."
        )
    }

    func testSystemRequestUsesTheLocalMorning() throws {
        let source = try source(.oneDayBefore, start: (2026, 12, 1))
        let reminder = try XCTUnwrap(
            planner.reminders(for: [source], after: try date(2026, 12, 25)).first
        )
        let request = SystemReminderCenter.request(reminder, calendar: calendar)
        let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
        XCTAssertFalse(trigger.repeats)
        XCTAssertNil(trigger.dateComponents.timeZone)
        XCTAssertEqual(trigger.dateComponents.year, 2026)
        XCTAssertEqual(trigger.dateComponents.month, 12)
        XCTAssertEqual(trigger.dateComponents.day, 31)
        XCTAssertEqual(trigger.dateComponents.hour, 9)
        XCTAssertEqual(request.identifier, reminder.identifier)
        XCTAssertEqual(request.content.title, "Music")
    }

    func testSubscriptionsAreSilentUnlessTurnedOn() throws {
        let subscription = try subscription(reminder: nil)
        XCTAssertNil(subscription.reminderSource(in: calendar))
        subscription.reminderDaysBefore = 3
        XCTAssertEqual(subscription.reminderSource(in: calendar)?.timing, .threeDaysBefore)
        subscription.reminderDaysBefore = 5
        XCTAssertNil(subscription.reminderSource(in: calendar))
    }

    func testPausingStopsAndResumingRestoresReminders() throws {
        let subscription = try subscription(reminder: .oneDayBefore)
        subscription.setActive(false, at: try date(2026, 12, 11))
        XCTAssertNil(subscription.reminderSource(in: calendar))
        subscription.setActive(true, at: try date(2027, 2, 11))

        let source = try XCTUnwrap(subscription.reminderSource(in: calendar))
        XCTAssertEqual(
            planner.reminders(for: [source], after: try date(2027, 2, 11)).first?.fireAt,
            try date(2027, 3, 9, hour: 9)
        )
    }

    func testReminderFollowsAChangedPaymentDayAndPrice() throws {
        let subscription = try subscription(reminder: .oneDayBefore)
        subscription.setTerms(
            money: Money(minorUnits: 12_900, currency: .krw),
            billingCycle: .monthly,
            nextRenewalAt: try date(2027, 1, 20),
            at: try date(2026, 12, 25),
            calendar: calendar,
            rewritingHistory: false
        )
        let source = try XCTUnwrap(subscription.reminderSource(in: calendar))
        let reminder = try XCTUnwrap(planner.reminders(for: [source], after: try date(2026, 12, 25)).first)
        XCTAssertEqual(reminder.fireAt, try date(2027, 1, 19, hour: 9))
        XCTAssertEqual(reminder.body, "내일(1월 20일) ₩12,900 결제돼요.")
    }

    private func subscription(reminder: ReminderTiming?) throws -> RecurringSubscription {
        RecurringSubscription(
            name: "Music",
            money: Money(minorUnits: 10_900, currency: .krw),
            billingCycle: .monthly,
            startedAt: try date(2026, 9, 10),
            nextRenewalAt: try date(2026, 12, 10),
            timeZone: calendar.timeZone,
            reminder: reminder
        )
    }

    private func source(
        _ timing: ReminderTiming,
        start: (Int, Int, Int),
        cycle: BillingCycle = .monthly
    ) throws -> ReminderSource {
        let start = try date(start.0, start.1, start.2)
        return ReminderSource(
            id: UUID(),
            name: "Music",
            money: Money(minorUnits: 10_900, currency: .krw),
            timing: timing,
            schedule: RenewalSchedule(cycle: cycle, startedAt: start, nextRenewalAt: start)
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) throws -> Date {
        try XCTUnwrap(
            calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))
        )
    }
}
