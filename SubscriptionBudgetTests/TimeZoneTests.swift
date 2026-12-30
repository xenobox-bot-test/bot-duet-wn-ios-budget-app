import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class TimeZoneTests: XCTestCase {
    private var seoul: Calendar!
    private var losAngeles: Calendar!
    private var container: ModelContainer!
    private var expenses: ExpenseStore { ExpenseStore(context: container.mainContext) }
    private var subscriptions: SubscriptionStore { SubscriptionStore(context: container.mainContext) }

    override func setUpWithError() throws {
        seoul = try calendar("Asia/Seoul")
        losAngeles = try calendar("America/Los_Angeles")
        container = try AppStore.openInMemory()
    }

    func testExpenseKeepsItsDayAndMonthAfterMovingWest() throws {
        let expense = try addExpense(2026, 11, 1, hour: 0, in: seoul)

        XCTAssertEqual(day(expense.spentDate(in: losAngeles), in: losAngeles), "2026-11-01")
        XCTAssertEqual(try sectionMonths([expense], in: losAngeles), ["2026-11-01"])
        XCTAssertEqual(day(expense.spentDate(in: seoul), in: seoul), "2026-11-01")
    }

    func testExpenseKeepsItsDayAndMonthAfterMovingEast() throws {
        let expense = try addExpense(2026, 10, 31, hour: 23, in: losAngeles)

        XCTAssertEqual(day(expense.spentDate(in: seoul), in: seoul), "2026-10-31")
        XCTAssertEqual(try sectionMonths([expense], in: seoul), ["2026-10-01"])
    }

    func testExportedDaysDoNotMove() throws {
        let expense = try addExpense(2026, 11, 1, hour: 0, in: seoul)
        let subscription = try addSubscription(start: (2026, 1, 1), renewal: (2026, 12, 1), in: seoul)

        let expenseFile = CSVExporter(calendar: losAngeles)
            .expenses([try expense.exportRow(calendar: losAngeles)])
        XCTAssertEqual(expenseFile.rows.first?.first, "2026-11-01")

        let today = try date(2026, 11, 15, in: losAngeles)
        let subscriptionFile = CSVExporter(calendar: losAngeles)
            .subscriptions([try subscription.exportRow(today: today, calendar: losAngeles)])
        XCTAssertEqual(subscriptionFile.rows.first?[5], "2026-01-01")
        XCTAssertEqual(subscriptionFile.rows.first?[6], "2026-12-01")
    }

    func testPaymentsKeepTheirDaysAfterMovingWest() throws {
        let subscription = try addSubscription(start: (2026, 9, 1), renewal: (2026, 12, 1), in: seoul)

        XCTAssertEqual(
            try payments(subscription, months: 8...12, in: losAngeles),
            [nil, "2026-09-01", "2026-10-01", "2026-11-01", "2026-12-01"]
        )
    }

    func testMonthEndPaymentsKeepTheirDaysAfterMovingEast() throws {
        let subscription = try addSubscription(
            start: (2026, 8, 31), renewal: (2026, 12, 31), hour: 23, in: losAngeles
        )

        XCTAssertEqual(
            try payments(subscription, months: 8...12, in: seoul),
            ["2026-08-31", "2026-09-30", "2026-10-31", "2026-11-30", "2026-12-31"]
        )
    }

    func testPausedMonthsStayTheSameAfterMovingWest() throws {
        let subscription = try addSubscription(start: (2026, 8, 10), renewal: (2026, 12, 10), in: seoul)
        subscription.setActive(false, at: try date(2026, 9, 10, in: seoul))
        subscription.setActive(true, at: try date(2026, 11, 10, in: seoul))
        subscription.setActive(false, at: try date(2026, 12, 10, in: seoul))

        let expected = ["2026-08-10", "2026-09-10", nil, "2026-11-10", "2026-12-10"]
        XCTAssertEqual(try payments(subscription, months: 8...12, in: seoul), expected)
        XCTAssertEqual(try payments(subscription, months: 8...12, in: losAngeles), expected)
    }

    func testPastTermsKeepTheirDaysAfterMovingWest() throws {
        let subscription = try addSubscription(start: (2026, 9, 1), renewal: (2026, 12, 1), in: seoul)
        try subscriptions.update(
            subscription,
            with: values(start: (2026, 9, 1), renewal: (2026, 12, 15), in: seoul),
            at: date(2026, 12, 1, in: seoul),
            calendar: seoul
        )

        XCTAssertEqual(
            try payments(subscription, months: 9...12, in: losAngeles),
            ["2026-09-01", "2026-10-01", "2026-11-01", "2026-12-15"]
        )
    }

    func testEditingAbroadKeepsDaysAtHome() throws {
        let subscription = try addSubscription(start: (2026, 9, 1), renewal: (2026, 12, 1), in: seoul)
        var draft = try SubscriptionDraft(subscription: subscription, calendar: losAngeles, locale: locale)
        XCTAssertEqual(day(draft.startedAt, in: losAngeles), "2026-09-01")
        XCTAssertEqual(day(draft.nextRenewalAt, in: losAngeles), "2026-12-01")
        draft.name = "Radio"
        draft.isActive = false
        try subscriptions.update(
            subscription,
            with: draft.validated(calendar: losAngeles, locale: locale),
            at: date(2026, 11, 1, hour: 20, in: losAngeles),
            calendar: losAngeles
        )

        let expected = ["2026-09-01", "2026-10-01", "2026-11-01", nil]
        XCTAssertTrue(subscription.pastTerms.isEmpty)
        XCTAssertEqual(try payments(subscription, months: 9...12, in: losAngeles), expected)
        XCTAssertEqual(try payments(subscription, months: 9...12, in: seoul), expected)
    }

    func testEditingExpenseAbroadKeepsTheChosenDay() throws {
        let expense = try addExpense(2026, 11, 1, hour: 0, in: seoul)
        var draft = try ExpenseDraft(expense: expense, calendar: losAngeles, locale: locale)
        XCTAssertEqual(day(draft.spentAt, in: losAngeles), "2026-11-01")
        draft.spentAt = try date(2026, 11, 30, hour: 20, in: losAngeles)
        try expenses.update(expense, with: draft.validated(locale: locale), calendar: losAngeles)

        XCTAssertEqual(day(expense.spentDate(in: losAngeles), in: losAngeles), "2026-11-30")
        XCTAssertEqual(day(expense.spentDate(in: seoul), in: seoul), "2026-11-30")
    }

    func testFiltersFindAnExpenseOnTheDayItShows() throws {
        let abroad = try addExpense(2026, 11, 30, hour: 20, in: losAngeles)
        let today = try date(2026, 12, 2, in: seoul)
        XCTAssertEqual(day(abroad.spentDate(in: seoul), in: seoul), "2026-11-30")

        var filter = RecordFilter()
        filter.period = .thisMonth
        XCTAssertFalse(filter.matches(expense: abroad, today: today, calendar: seoul))
        filter.period = .lastMonth
        XCTAssertTrue(filter.matches(expense: abroad, today: today, calendar: seoul))

        filter = RecordFilter()
        filter.days = DayRange(first: try date(2026, 11, 29, in: seoul), last: try date(2026, 11, 30, in: seoul))
        XCTAssertTrue(filter.matches(expense: abroad, today: today, calendar: seoul))
        filter.days = DayRange(first: try date(2026, 12, 1, in: seoul), last: today)
        XCTAssertFalse(filter.matches(expense: abroad, today: today, calendar: seoul))
    }

    func testMissingZoneReadsDatesInTheCurrentZone() throws {
        let expense = try addExpense(2026, 11, 1, hour: 9, in: seoul)
        let subscription = try addSubscription(start: (2026, 9, 1), renewal: (2026, 12, 1), in: seoul)
        expense.timeZoneIdentifier = nil
        subscription.timeZoneIdentifier = "Nowhere/Unknown"

        XCTAssertEqual(expense.spentDate(in: losAngeles), expense.spentAt)
        XCTAssertEqual(subscription.startDate(in: seoul), subscription.startedAt)
    }

    func testDayIsKeptWhereMidnightDoesNotExist() throws {
        let saoPaulo = try calendar("America/Sao_Paulo")
        let moved = WallClock.move(
            try date(2018, 11, 4, in: seoul), from: seoul.timeZone, to: saoPaulo.timeZone
        )
        XCTAssertEqual(day(moved, in: saoPaulo), "2018-11-04")
    }

    private let locale = Locale(identifier: "ko_KR")

    private func addExpense(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        hour: Int,
        in calendar: Calendar
    ) throws -> Expense {
        try expenses.add(
            ValidExpense(
                title: "Lunch",
                money: Money(minorUnits: 9_000, currency: .krw),
                spentAt: date(year, month, day, hour: hour, in: calendar),
                category: .food,
                note: ""
            ),
            calendar: calendar
        )
    }

    private func addSubscription(
        start: (Int, Int, Int),
        renewal: (Int, Int, Int),
        hour: Int = 0,
        in calendar: Calendar
    ) throws -> RecurringSubscription {
        try subscriptions.add(
            values(start: start, renewal: renewal, hour: hour, in: calendar), calendar: calendar
        )
    }

    private func values(
        start: (Int, Int, Int),
        renewal: (Int, Int, Int),
        hour: Int = 0,
        in calendar: Calendar
    ) throws -> ValidSubscription {
        ValidSubscription(
            name: "Music",
            money: Money(minorUnits: 10_900, currency: .krw),
            billingCycle: .monthly,
            startedAt: try date(start.0, start.1, start.2, hour: hour, in: calendar),
            nextRenewalAt: try date(renewal.0, renewal.1, renewal.2, hour: hour, in: calendar),
            category: .entertainment,
            isActive: true
        )
    }

    private func payments(
        _ subscription: RecurringSubscription,
        months: ClosedRange<Int>,
        in calendar: Calendar
    ) throws -> [String?] {
        let planned = try subscription.planned(in: calendar)
        return try months.map { month in
            planned
                .payment(inMonthOf: try date(2026, month, 1, in: calendar), calendar: calendar)
                .map { day($0.date, in: calendar) }
        }
    }

    private func sectionMonths(_ expenses: [Expense], in calendar: Calendar) throws -> [String] {
        MonthSection
            .group(expenses, by: { $0.spentDate(in: calendar) }, calendar: calendar)
            .map { day($0.month, in: calendar) }
    }

    private func calendar(_ identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: identifier))
        return calendar
    }

    private func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        hour: Int = 0,
        in calendar: Calendar
    ) throws -> Date {
        try XCTUnwrap(
            calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))
        )
    }

    private func day(_ date: Date, in calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
