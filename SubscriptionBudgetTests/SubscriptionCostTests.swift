import XCTest
@testable import SubscriptionBudget

@MainActor
final class SubscriptionCostTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testYearlyCost() throws {
        XCTAssertEqual(try RecurringCharge(money: won(10_900), cycle: .monthly).yearlyCost(), won(130_800))
        XCTAssertEqual(try RecurringCharge(money: won(99_000), cycle: .yearly).yearlyCost(), won(99_000))
        XCTAssertEqual(try RecurringCharge(money: won(30_000), cycle: .quarterly).yearlyCost(), won(120_000))
        XCTAssertEqual(try RecurringCharge(money: won(60_000), cycle: .halfYearly).yearlyCost(), won(120_000))
        XCTAssertEqual(
            try SpendingCalculator.monthlyFixedTotalsByCurrency(of: [
                RecurringCharge(money: won(30_000), cycle: .quarterly),
                RecurringCharge(money: won(60_000), cycle: .halfYearly)
            ]),
            [won(20_000)]
        )
        XCTAssertThrowsError(try RecurringCharge(money: won(.max), cycle: .monthly).yearlyCost())
        XCTAssertEqual(
            try SpendingCalculator.yearlyFixedTotalsByCurrency(of: [
                RecurringCharge(money: won(10_900), cycle: .monthly),
                RecurringCharge(money: won(99_000), cycle: .yearly),
                RecurringCharge(money: Money(minorUnits: 799, currency: .usd), cycle: .monthly)
            ]),
            [won(229_800), Money(minorUnits: 9_588, currency: .usd)]
        )
    }

    func testMostExpensiveSubscriptionComesFirst() throws {
        let start = try date(2026, 1, 1)
        let rows: [(String, Money, BillingCycle, Bool)] = [
            ("paused", won(900_000), .monthly, false),
            ("cheap", won(5_000), .monthly, true),
            ("yearly", won(99_000), .yearly, true),
            ("dollars", Money(minorUnits: 99_900, currency: .usd), .monthly, true),
            ("music", won(10_900), .monthly, true),
            ("cinema", won(10_900), .monthly, true)
        ]
        var subscriptions = rows.map { name, money, cycle, isActive in
            RecurringSubscription(
                name: name,
                money: money,
                billingCycle: cycle,
                startedAt: start,
                nextRenewalAt: start,
                isActive: isActive
            )
        }
        let unknown = RecurringSubscription(
            name: "unknown", money: won(1), billingCycle: .monthly, startedAt: start, nextRenewalAt: start
        )
        unknown.currencyCode = "XXX"
        subscriptions.insert(unknown, at: 0)

        XCTAssertEqual(
            RecurringSubscription.mostExpensiveFirst(subscriptions).map(\.name),
            ["cinema", "music", "yearly", "cheap", "dollars", "unknown", "paused"]
        )
    }

    func testPaidSoFarCountsPaymentsUpToToday() throws {
        let subscription = try subscription(start: date(2026, 9, 25))
        XCTAssertEqual(try paid(subscription, on: date(2026, 12, 24)), [3, 30_000])
        XCTAssertEqual(try paid(subscription, on: date(2026, 12, 25)), [4, 40_000])
        XCTAssertEqual(try paid(subscription, on: date(2026, 9, 24)), [0])
        XCTAssertEqual(try paid(subscription, on: date(2026, 1, 1)), [0])
    }

    func testPaidSoFarFollowsPriceChangesPausesAndTheYearlyCycle() throws {
        let subscription = try subscription(start: date(2026, 8, 31))
        subscription.setTerms(
            money: Money(minorUnits: 799, currency: .usd),
            billingCycle: .monthly,
            nextRenewalAt: try date(2026, 11, 30),
            at: try date(2026, 11, 1),
            calendar: calendar,
            rewritingHistory: false
        )
        subscription.setActive(false, at: try date(2026, 12, 1))
        let paid = try PaidSoFar(
            subscription.planned(in: calendar), today: date(2027, 3, 31), calendar: calendar
        )
        XCTAssertEqual(paid.count, 4)
        XCTAssertEqual(paid.totals, [won(30_000), Money(minorUnits: 799, currency: .usd)])

        let yearly = try self.subscription(start: date(2024, 2, 29), cycle: .yearly)
        XCTAssertEqual(try self.paid(yearly, on: date(2027, 2, 28)), [4, 40_000])
        XCTAssertEqual(try self.paid(yearly, on: date(2027, 2, 27)), [3, 30_000])
    }

    func testHistoryGroupsPaymentsByYearAndShowsPriceChanges() throws {
        let subscription = try subscription(start: date(2025, 11, 30))
        try change(subscription, to: won(12_000), on: date(2026, 1, 5))
        try change(subscription, to: won(9_000), on: date(2026, 3, 5))
        try change(subscription, to: Money(minorUnits: 799, currency: .usd), on: date(2026, 4, 5))
        let paid = try PaidSoFar(
            subscription.planned(in: calendar), today: date(2026, 5, 1), calendar: calendar
        )

        let history = try PaymentHistory(newestFirst: paid.payments, calendar: calendar)

        XCTAssertEqual(history.years.map(\.start), [try date(2026, 1, 1), try date(2025, 1, 1)])
        XCTAssertEqual(history.years.map(\.totals), [
            [won(33_000), Money(minorUnits: 799, currency: .usd)],
            [won(20_000)]
        ])
        XCTAssertEqual(history.years[0].entries.map(\.payment.date), [
            try date(2026, 4, 30), try date(2026, 3, 30), try date(2026, 2, 28), try date(2026, 1, 30)
        ])
        XCTAssertEqual(history.years[0].entries.map(\.change), [nil, won(-3_000), nil, won(2_000)])
        XCTAssertEqual(history.years[1].entries.map(\.change), [nil, nil])
        XCTAssertTrue(try PaymentHistory(newestFirst: [], calendar: calendar).years.isEmpty)
    }

    func testPriceRiseComparesTheLastPaymentsOfTwoYears() throws {
        let year2025 = try date(2025, 1, 1)..<date(2026, 1, 1)
        let year2026 = try date(2026, 1, 1)..<date(2026, 5, 1)
        let subscription = try subscription(start: date(2025, 3, 30))
        XCTAssertNil(try rise(of: subscription, in: year2026))
        try change(subscription, to: won(12_000), on: date(2026, 1, 5))
        try change(subscription, to: won(11_000), on: date(2026, 3, 5))
        let rise = try XCTUnwrap(self.rise(of: subscription, in: year2026))
        XCTAssertEqual(rise.increase, won(1_000))
        XCTAssertEqual(rise.price, won(11_000))
        XCTAssertNil(try self.rise(of: subscription, in: year2025))

        try change(subscription, to: won(9_000), on: date(2026, 4, 5))
        XCTAssertNil(try self.rise(of: subscription, in: year2026))
    }

    func testPriceRiseIsNotComparedAcrossCurrenciesOrCycles() throws {
        let year = try date(2026, 1, 1)..<date(2026, 5, 1)
        let dollars = try subscription(start: date(2025, 11, 30))
        try change(dollars, to: Money(minorUnits: 1_599_900, currency: .usd), on: date(2026, 1, 5))
        XCTAssertNil(try rise(of: dollars, in: year))

        let yearly = try subscription(start: date(2025, 11, 30))
        yearly.setTerms(
            money: won(100_000),
            billingCycle: .yearly,
            nextRenewalAt: try date(2026, 2, 28),
            at: try date(2026, 1, 5),
            calendar: calendar,
            rewritingHistory: false
        )
        XCTAssertNil(try rise(of: yearly, in: year))
    }

    private func rise(of subscription: RecurringSubscription, in period: Range<Date>) throws -> PriceRise? {
        PriceRise(try subscription.planned(in: calendar), in: period, calendar: calendar)
    }

    private func change(_ subscription: RecurringSubscription, to money: Money, on day: Date) throws {
        subscription.setTerms(
            money: money,
            billingCycle: .monthly,
            nextRenewalAt: subscription.nextRenewalAt,
            at: day,
            calendar: calendar,
            rewritingHistory: false
        )
    }

    private func paid(_ subscription: RecurringSubscription, on today: Date) throws -> [Int] {
        let paid = try PaidSoFar(subscription.planned(in: calendar), today: today, calendar: calendar)
        return [paid.count] + paid.totals.map(\.minorUnits)
    }

    private func subscription(start: Date, cycle: BillingCycle = .monthly) throws -> RecurringSubscription {
        RecurringSubscription(
            name: "x",
            money: won(10_000),
            billingCycle: cycle,
            startedAt: start,
            nextRenewalAt: start,
            timeZone: calendar.timeZone
        )
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
