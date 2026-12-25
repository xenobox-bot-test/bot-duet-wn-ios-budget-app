import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class PastTermsTests: XCTestCase {
    private var calendar: Calendar!
    private var container: ModelContainer!
    private var store: SubscriptionStore { SubscriptionStore(context: container.mainContext) }

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        container = try AppStore.openInMemory()
    }

    func testPriceChangeAppliesFromThatMonth() throws {
        let subscription = try add(won(10_900))
        try store.update(
            subscription, with: values(won(14_900)), at: date(2026, 12, 25), calendar: calendar
        )

        XCTAssertEqual(try money(subscription, 2026, 11), won(10_900))
        XCTAssertEqual(try money(subscription, 2026, 12), won(14_900))
        XCTAssertEqual(try money(subscription, 2027, 1), won(14_900))
        XCTAssertEqual(try subscription.charge().money, won(14_900))
    }

    func testEachPriceKeepsItsOwnMonths() throws {
        let subscription = try add(won(1_000))
        try store.update(subscription, with: values(won(2_000)), at: date(2026, 10, 1), calendar: calendar)
        try store.update(subscription, with: values(won(3_000)), at: date(2026, 12, 1), calendar: calendar)
        try store.update(subscription, with: values(won(4_000)), at: date(2026, 12, 31), calendar: calendar)

        XCTAssertEqual(
            try (9...12).map { try money(subscription, 2026, $0) },
            [won(1_000), won(2_000), won(2_000), won(4_000)]
        )
        XCTAssertEqual(subscription.pastTerms.count, 2)
    }

    func testRewritingHistoryReplacesEveryMonth() throws {
        let subscription = try add(won(1_000))
        try store.update(subscription, with: values(won(2_000)), at: date(2026, 11, 1), calendar: calendar)
        try store.update(
            subscription,
            with: values(won(2_500)),
            rewritingHistory: true,
            at: date(2026, 12, 25),
            calendar: calendar
        )

        XCTAssertEqual(
            try (9...12).map { try money(subscription, 2026, $0) },
            Array(repeating: won(2_500), count: 4)
        )
        XCTAssertTrue(subscription.pastTerms.isEmpty)
    }

    func testCurrencyChangeKeepsPastCurrency() throws {
        let subscription = try add(won(10_900))
        let dollars = Money(minorUnits: 799, currency: .usd)
        try store.update(subscription, with: values(dollars), at: date(2026, 12, 25), calendar: calendar)

        XCTAssertEqual(try money(subscription, 2026, 11), won(10_900))
        XCTAssertEqual(try money(subscription, 2026, 12), dollars)
    }

    func testCycleChangeKeepsPastMonthlyPayments() throws {
        let subscription = try add(won(10_900))
        try store.update(
            subscription,
            with: values(won(99_000), cycle: .yearly, nextRenewalAt: date(2027, 1, 10)),
            at: date(2026, 12, 25),
            calendar: calendar
        )

        XCTAssertEqual(try money(subscription, 2026, 10), won(10_900))
        XCTAssertEqual(try money(subscription, 2026, 11), won(10_900))
        XCTAssertNil(try money(subscription, 2026, 12))
        XCTAssertEqual(try money(subscription, 2027, 1), won(99_000))
        XCTAssertNil(try money(subscription, 2027, 2))
    }

    func testRenewalDayChangeKeepsPastDays() throws {
        let subscription = try add(won(10_900))
        try store.update(
            subscription,
            with: values(won(10_900), nextRenewalAt: date(2026, 12, 28)),
            at: date(2026, 12, 25),
            calendar: calendar
        )

        XCTAssertEqual(try payment(subscription, 2026, 11)?.date, try date(2026, 11, 10))
        XCTAssertEqual(try payment(subscription, 2026, 12)?.date, try date(2026, 12, 28))
    }

    func testCategoryChangeKeepsPastBudgetWarnings() throws {
        let subscription = try add(won(10_900))
        let limits = [
            BudgetLimit(category: .entertainment, limit: won(10_000)),
            BudgetLimit(category: .productivity, limit: won(10_000))
        ]
        XCTAssertEqual(try exceeded(subscription, 2026, 11, limits: limits), [.entertainment])

        try store.update(
            subscription,
            with: values(won(10_900), category: .productivity),
            at: date(2026, 12, 25),
            calendar: calendar
        )

        XCTAssertEqual(try exceeded(subscription, 2026, 11, limits: limits), [.entertainment])
        XCTAssertEqual(try exceeded(subscription, 2026, 12, limits: limits), [.productivity])
        XCTAssertTrue(subscription.pastTerms.isEmpty)
    }

    func testRewritingHistoryReplacesPastCategories() throws {
        let subscription = try add(won(1_000))
        try store.update(
            subscription, with: values(won(1_000), category: .food), at: date(2026, 11, 1), calendar: calendar
        )
        XCTAssertEqual(
            try (10...11).map { try payment(subscription, 2026, $0)?.category },
            [.entertainment, .food]
        )

        try store.update(
            subscription,
            with: values(won(1_000), category: .health),
            rewritingHistory: true,
            at: date(2026, 12, 25),
            calendar: calendar
        )
        XCTAssertEqual(
            try (10...12).map { try payment(subscription, 2026, $0)?.category },
            [.health, .health, .health]
        )
    }

    func testPriceAndCategoryHistoriesStayIndependent() throws {
        let subscription = try add(won(1_000))
        try store.update(subscription, with: values(won(2_000)), at: date(2026, 10, 1), calendar: calendar)
        try store.update(
            subscription, with: values(won(2_000), category: .food), at: date(2026, 12, 1), calendar: calendar
        )

        let payments = try (9...12).map { try payment(subscription, 2026, $0) }
        XCTAssertEqual(payments.map { $0?.money }, [won(1_000), won(2_000), won(2_000), won(2_000)])
        XCTAssertEqual(
            payments.map { $0?.category },
            [.entertainment, .entertainment, .entertainment, .food]
        )
    }

    func testOtherEditsAndNewSubscriptionsKeepNoHistory() throws {
        let subscription = try add(won(10_900))
        try store.update(
            subscription, with: values(won(10_900), name: "Radio"), at: date(2026, 12, 25), calendar: calendar
        )
        XCTAssertTrue(subscription.pastTerms.isEmpty)
        XCTAssertTrue(subscription.pastCategories.isEmpty)

        let recent = try store.add(
            values(won(1_000), startedAt: date(2026, 12, 1)), calendar: calendar
        )
        try store.update(recent, with: values(won(2_000), category: .food), at: date(2026, 12, 25), calendar: calendar)
        XCTAssertTrue(recent.pastTerms.isEmpty)
        XCTAssertTrue(recent.pastCategories.isEmpty)
    }

    func testPastPriceStillSkipsPausedMonths() throws {
        let subscription = try add(won(1_000))
        subscription.setActive(false, at: try date(2026, 9, 20))
        subscription.setActive(true, at: try date(2026, 11, 5))
        try store.update(subscription, with: values(won(2_000)), at: date(2026, 12, 25), calendar: calendar)

        XCTAssertEqual(
            try (9...12).map { try money(subscription, 2026, $0) },
            [won(1_000), nil, won(1_000), won(2_000)]
        )
    }

    func testPastTermsSurviveReopeningTheStore() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        try autoreleasepool {
            container = try AppStore.open(at: url)
            let subscription = try add(won(10_900))
            try store.update(
                subscription, with: values(won(14_900), category: .food), at: date(2026, 12, 25), calendar: calendar
            )
        }
        container = try AppStore.open(at: url)
        let saved = try XCTUnwrap(
            container.mainContext.fetch(FetchDescriptor<RecurringSubscription>()).first
        )
        XCTAssertEqual(try money(saved, 2026, 11), won(10_900))
        XCTAssertEqual(try money(saved, 2026, 12), won(14_900))
        XCTAssertEqual(try payment(saved, 2026, 11)?.category, .entertainment)
        XCTAssertEqual(try payment(saved, 2026, 12)?.category, .food)
    }

    private func add(_ money: Money) throws -> RecurringSubscription {
        try store.add(values(money), calendar: calendar)
    }

    private func values(
        _ money: Money,
        name: String = "Music",
        cycle: BillingCycle = .monthly,
        startedAt: Date? = nil,
        nextRenewalAt: Date? = nil,
        category: SpendingCategory = .entertainment
    ) throws -> ValidSubscription {
        ValidSubscription(
            name: name,
            money: money,
            billingCycle: cycle,
            startedAt: try startedAt ?? date(2026, 8, 10),
            nextRenewalAt: try nextRenewalAt ?? date(2026, 12, 10),
            category: category,
            isActive: true
        )
    }

    private func exceeded(
        _ subscription: RecurringSubscription,
        _ year: Int,
        _ month: Int,
        limits: [BudgetLimit]
    ) throws -> [SpendingCategory] {
        let plan = MonthlyPlan(
            subscriptions: [try subscription.planned(in: calendar)],
            monthOf: try date(year, month, 1),
            calendar: calendar
        )
        return try MonthlySummary(
            expenses: [],
            subscriptions: plan.payments.map { SpendingItem(category: $0.category, money: $0.money) },
            limits: limits
        ).categories(at: .exceeded).map(\.category)
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }

    private func money(_ subscription: RecurringSubscription, _ year: Int, _ month: Int) throws -> Money? {
        try payment(subscription, year, month)?.money
    }

    private func payment(
        _ subscription: RecurringSubscription,
        _ year: Int,
        _ month: Int
    ) throws -> PlannedPayment? {
        try subscription.planned(in: calendar).payment(inMonthOf: date(year, month, 1), calendar: calendar)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
