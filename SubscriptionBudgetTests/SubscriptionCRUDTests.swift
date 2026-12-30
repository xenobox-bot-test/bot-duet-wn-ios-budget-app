import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class SubscriptionCRUDTests: XCTestCase {
    private let locale = Locale(identifier: "ko_KR")
    private let calendar = Calendar(identifier: .gregorian)
    private var verificationContext: ModelContext?
    private let today = Date(timeIntervalSince1970: 1_798_182_000)

    func testDraftRejectsInvalidInput() {
        assertInvalid(.emptyName) { $0.name = "  " }
        assertInvalid(.invalidAmount) { $0.amountText = "0" }
        assertInvalid(.invalidAmount) { $0.amountText = "12.5" }
        assertInvalid(.renewalBeforeStart) { $0.nextRenewalAt = $0.startedAt.addingTimeInterval(-172_800) }
    }

    func testTrialStartsWithTheFirstPayment() throws {
        var draft = SubscriptionDraft(today: today, calendar: calendar)
        let usual = draft
        draft.startTrial(today: today, calendar: calendar)
        let firstPayment = try XCTUnwrap(calendar.date(byAdding: .month, value: 1, to: today))
        XCTAssertEqual(draft.startedAt, firstPayment)
        XCTAssertEqual(draft.nextRenewalAt, firstPayment)

        draft.startedAt = today.addingTimeInterval(5 * 86_400)
        draft.billingCycle = .yearly
        draft.suggestRenewal(today: today, calendar: calendar)
        XCTAssertEqual(draft.nextRenewalAt, draft.startedAt)

        draft.billingCycle = .monthly
        draft.endTrial(today: today, calendar: calendar)
        XCTAssertEqual(draft, usual)
    }

    func testReminderIsOfferedInTimeForTheFirstPayment() {
        var draft = SubscriptionDraft(today: today, calendar: calendar)
        XCTAssertNil(draft.reminderBeforeFirstPayment(today: today, calendar: calendar))
        let expected: [(days: Int, timing: ReminderTiming)] = [
            (30, .threeDaysBefore), (4, .threeDaysBefore), (3, .oneDayBefore), (2, .oneDayBefore), (1, .sameDay)
        ]
        for (days, timing) in expected {
            draft.startedAt = today.addingTimeInterval(Double(days) * 86_400)
            XCTAssertEqual(
                draft.reminderBeforeFirstPayment(today: today, calendar: calendar), timing, "\(days)"
            )
        }
        draft.isActive = false
        XCTAssertNil(draft.reminderBeforeFirstPayment(today: today, calendar: calendar))
        draft.isActive = true
        draft.reminder = .oneWeekBefore
        XCTAssertNil(draft.reminderBeforeFirstPayment(today: today, calendar: calendar))
    }

    func testAddPersistsValidatedDraft() throws {
        let container = try AppStore.openInMemory()
        try SubscriptionStore(context: container.mainContext).add(validValues())

        let saved = try XCTUnwrap(fetch(container).first)
        XCTAssertEqual(saved.name, "음악")
        XCTAssertEqual(try saved.charge().money, Money(minorUnits: 10_900, currency: .krw))
    }

    func testSubscriptionsAreFoundByNameWhateverTheCaseAndSpaces() throws {
        let container = try AppStore.openInMemory()
        let store = SubscriptionStore(context: container.mainContext)
        for (name, isActive) in [("Music", true), ("music ", false), ("Music Plus", true)] {
            container.mainContext.insert(
                RecurringSubscription(
                    name: name,
                    money: Money(minorUnits: 100, currency: .krw),
                    billingCycle: .monthly,
                    startedAt: today,
                    nextRenewalAt: today,
                    isActive: isActive
                )
            )
        }

        XCTAssertEqual(try store.subscriptions(named: " MUSIC").count, 2)
        XCTAssertEqual(try store.subscriptions(named: "music plus").map(\.isActive), [true])
        XCTAssertTrue(try store.subscriptions(named: "Mus").isEmpty)
        XCTAssertTrue(try store.subscriptions(named: "  ").isEmpty)
    }

    func testEditReplacesEveryField() throws {
        let container = try AppStore.openInMemory()
        let store = SubscriptionStore(context: container.mainContext)
        let subscription = try store.add(validValues())
        let identifier = subscription.id

        var draft = try SubscriptionDraft(subscription: subscription, calendar: calendar, locale: locale)
        draft.name = "클라우드"
        draft.currency = .usd
        draft.amountText = "99.99"
        draft.billingCycle = .yearly
        draft.startedAt = today.addingTimeInterval(86_400)
        draft.nextRenewalAt = today.addingTimeInterval(864_000)
        draft.category = .productivity
        draft.isActive = false
        draft.lastDay = today.addingTimeInterval(1_728_000)
        draft.reminder = .threeDaysBefore
        draft.note = "가족 요금제"
        try store.update(subscription, with: draft.validated(calendar: calendar, locale: locale))

        let all = try fetch(container)
        let saved = try XCTUnwrap(all.first)
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(saved.id, identifier)
        XCTAssertEqual(try SubscriptionDraft(subscription: saved, calendar: calendar, locale: locale), draft)
    }

    func testPauseDateFollowsActivityChanges() throws {
        let container = try AppStore.openInMemory()
        let store = SubscriptionStore(context: container.mainContext)
        let subscription = try store.add(validValues(), at: today)
        XCTAssertNil(subscription.pausedAt)

        let pausedOn = today.addingTimeInterval(86_400)
        var draft = try SubscriptionDraft(subscription: subscription, calendar: calendar, locale: locale)
        draft.isActive = false
        let paused = try draft.validated(calendar: calendar, locale: locale)
        try store.update(subscription, with: paused, at: pausedOn)
        try store.update(subscription, with: paused, at: pausedOn.addingTimeInterval(86_400))
        XCTAssertEqual(subscription.pausedAt, pausedOn)
        XCTAssertTrue(subscription.hasPayments)

        let resumedOn = pausedOn.addingTimeInterval(864_000)
        try store.update(subscription, with: validValues(), at: resumedOn)
        let saved = try XCTUnwrap(fetch(container).first)
        XCTAssertTrue(saved.isActive)
        XCTAssertNil(saved.pausedAt)
        XCTAssertEqual(saved.pauses, [PausePeriod(pausedAt: pausedOn, resumedAt: resumedOn)])
        XCTAssertEqual(try saved.planned(in: calendar).schedule.pauses, saved.pauses)
    }

    func testPaymentsGoOnUntilTheChosenLastDay() throws {
        let container = try AppStore.openInMemory()
        let store = SubscriptionStore(context: container.mainContext)
        let subscription = try store.add(validValues(), at: today, calendar: calendar)
        let months = try (0...2).map {
            try XCTUnwrap(calendar.date(byAdding: .month, value: $0, to: today))
        }
        var draft = try SubscriptionDraft(subscription: subscription, calendar: calendar, locale: locale)
        draft.suggestLastDay(today: today)
        XCTAssertNil(draft.lastDay)
        draft.isActive = false
        draft.suggestLastDay(today: today)
        XCTAssertEqual(draft.lastDay, today)
        draft.lastDay = months[1]
        try store.update(
            subscription, with: draft.validated(calendar: calendar, locale: locale), at: today, calendar: calendar
        )

        let planned = try subscription.planned(in: calendar)
        XCTAssertEqual(
            months.map { planned.payment(inMonthOf: $0, calendar: calendar) != nil }, [true, true, false]
        )
        XCTAssertNil(subscription.savedByPausing(until: today, calendar: calendar))
        XCTAssertEqual(
            try SubscriptionDraft(subscription: subscription, calendar: calendar, locale: locale).lastDay,
            months[1]
        )

        try store.resume(subscription, at: today, calendar: calendar)
        XCTAssertNil(subscription.lastDay(in: calendar))
        XCTAssertTrue(subscription.pauses.isEmpty)
        let resumed = try subscription.planned(in: calendar)
        XCTAssertTrue(months.allSatisfy { resumed.payment(inMonthOf: $0, calendar: calendar) != nil })
    }

    func testResumingWithUnknownPauseDateAddsNoPeriod() throws {
        let container = try AppStore.openInMemory()
        let store = SubscriptionStore(context: container.mainContext)
        let subscription = try store.add(validValues())
        subscription.isActive = false

        try store.update(subscription, with: validValues(), at: today)

        XCTAssertTrue(subscription.isActive)
        XCTAssertTrue(subscription.pauses.isEmpty)
    }

    func testPausingKeepsPaymentsUpToThatDay() throws {
        let container = try AppStore.openInMemory()
        let store = SubscriptionStore(context: container.mainContext)
        let subscription = try store.add(validValues(), at: today, calendar: calendar)
        let nextMonth = try XCTUnwrap(calendar.date(byAdding: .month, value: 1, to: today))
        let laterMonth = try XCTUnwrap(calendar.date(byAdding: .month, value: 2, to: today))

        try store.pause(subscription, at: nextMonth, calendar: calendar)
        try store.pause(subscription, at: laterMonth, calendar: calendar)

        let saved = try XCTUnwrap(fetch(container).first)
        XCTAssertFalse(saved.isActive)
        XCTAssertEqual(saved.pausedAt, nextMonth)
        let planned = try saved.planned(in: calendar)
        XCTAssertNotNil(planned.payment(inMonthOf: today, calendar: calendar))
        XCTAssertNotNil(planned.payment(inMonthOf: nextMonth, calendar: calendar))
        XCTAssertNil(planned.payment(inMonthOf: laterMonth, calendar: calendar))
    }

    func testPausingSeveralLeavesTheOthersActive() throws {
        let container = try AppStore.openInMemory()
        let store = SubscriptionStore(context: container.mainContext)
        let first = try store.add(validValues(), at: today, calendar: calendar)
        let second = try store.add(validValues(), at: today, calendar: calendar)
        let kept = try store.add(validValues(), at: today, calendar: calendar)

        try store.pause([first, second], at: today, calendar: calendar)

        XCTAssertEqual([first, second, kept].map(\.isActive), [false, false, true])
        XCTAssertEqual([first, second, kept].map(\.pausedAt), [today, today, nil])
        XCTAssertEqual(try fetch(container).filter(\.isActive).count, 1)
    }

    func testResumingSkipsOnlyThePausedMonths() throws {
        let container = try AppStore.openInMemory()
        let store = SubscriptionStore(context: container.mainContext)
        let subscription = try store.add(validValues(), at: today, calendar: calendar)
        let months = try (0...3).map {
            try XCTUnwrap(calendar.date(byAdding: .month, value: $0, to: today))
        }

        try store.pause(subscription, at: months[0], calendar: calendar)
        try store.resume(subscription, at: months[2], calendar: calendar)
        try store.resume(subscription, at: months[3], calendar: calendar)

        let saved = try XCTUnwrap(fetch(container).first)
        XCTAssertTrue(saved.isActive)
        XCTAssertNil(saved.pausedAt)
        XCTAssertEqual(saved.pauses, [PausePeriod(pausedAt: months[0], resumedAt: months[2])])
        let planned = try saved.planned(in: calendar)
        XCTAssertEqual(
            months.map { planned.payment(inMonthOf: $0, calendar: calendar) != nil },
            [true, false, true, true]
        )
    }

    func testPausingAndResumingOnTheSameDaySkipsNothing() throws {
        let container = try AppStore.openInMemory()
        let store = SubscriptionStore(context: container.mainContext)
        let subscription = try store.add(validValues(), at: today, calendar: calendar)
        let nextMonth = try XCTUnwrap(calendar.date(byAdding: .month, value: 1, to: today))

        try store.pause(subscription, at: today, calendar: calendar)
        try store.resume(subscription, at: today.addingTimeInterval(60), calendar: calendar)

        let planned = try subscription.planned(in: calendar)
        XCTAssertNotNil(planned.payment(inMonthOf: today, calendar: calendar))
        XCTAssertNotNil(planned.payment(inMonthOf: nextMonth, calendar: calendar))
    }

    func testDeleteRemovesOnlySelectedSubscription() throws {
        let container = try AppStore.openInMemory()
        let store = SubscriptionStore(context: container.mainContext)
        let removed = try store.add(validValues())
        let kept = try store.add(validValues())
        let keptIdentifier = kept.id

        try store.delete(removed)

        XCTAssertEqual(try fetch(container).map(\.id), [keptIdentifier])
    }

    func testDeletedSubscriptionComesBackWithItsHistory() throws {
        let container = try AppStore.openInMemory()
        let store = SubscriptionStore(context: container.mainContext)
        let subscription = try store.add(validValues(), at: today, calendar: calendar)
        let month = MonthIndex.of(today, calendar: calendar)
        subscription.setActive(false, at: today.addingTimeInterval(86_400))
        subscription.setActive(true, at: today.addingTimeInterval(864_000))
        subscription.setActive(false, at: today.addingTimeInterval(1_728_000))
        subscription.pastTerms = [
            PastTerms(
                amountMinorUnits: 9_900,
                currencyCode: "USD",
                billingCycleCode: "yearly",
                nextRenewalAt: today,
                endsBeforeMonth: month
            )
        ]
        subscription.pastCategories = [PastCategory(categoryCode: "health", endsBeforeMonth: month)]
        subscription.currencyCode = "XXX"
        subscription.billingCycleCode = "weekly"
        subscription.categoryCode = "productivity"
        subscription.timeZoneIdentifier = "America/Los_Angeles"
        subscription.reminderDaysBefore = 3
        subscription.note = "가족 요금제"
        try container.mainContext.save()
        let before = DeletedSubscription(subscription)
        XCTAssertEqual(before.pauses.count, 1)

        let deleted = try store.delete(subscription)
        XCTAssertEqual(deleted, before)
        XCTAssertTrue(try fetch(container).isEmpty)

        try store.restore(deleted)
        XCTAssertEqual(try fetch(container).map(DeletedSubscription.init), [before])
    }

    func testRestoringKeepsASubscriptionThatIsAlreadyBack() throws {
        let container = try AppStore.openInMemory()
        let store = SubscriptionStore(context: container.mainContext)
        let deleted = try store.delete(store.add(validValues()))
        try store.restore(deleted)
        let restored = try XCTUnwrap(
            container.mainContext.fetch(FetchDescriptor<RecurringSubscription>()).first
        )
        restored.name = "클라우드"

        try store.restore(deleted)

        XCTAssertEqual(try container.mainContext.fetch(
            FetchDescriptor<RecurringSubscription>()
        ).map(\.name), ["클라우드"])
    }

    private func validDraft() -> SubscriptionDraft {
        var draft = SubscriptionDraft(today: today, calendar: calendar)
        draft.name = " 음악 "
        draft.amountText = "10,900"
        return draft
    }

    private func validValues() throws -> ValidSubscription {
        try validDraft().validated(calendar: calendar, locale: locale)
    }

    private func assertInvalid(
        _ expected: SubscriptionDraftError,
        line: UInt = #line,
        change: (inout SubscriptionDraft) -> Void
    ) {
        var draft = validDraft()
        change(&draft)
        XCTAssertThrowsError(
            try draft.validated(calendar: calendar, locale: locale),
            line: line
        ) { error in
            XCTAssertEqual(error as? SubscriptionDraftError, expected, line: line)
        }
    }

    private func fetch(_ container: ModelContainer) throws -> [RecurringSubscription] {
        let context = ModelContext(container)
        verificationContext = context
        return try context.fetch(FetchDescriptor<RecurringSubscription>())
    }
}
