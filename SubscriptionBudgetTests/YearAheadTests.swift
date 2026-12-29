import XCTest
@testable import SubscriptionBudget

final class YearAheadTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testTwelveMonthsStartWithTheNextOne() throws {
        let ahead = try YearAhead(
            subscriptions: [
                subscription(won(10_000), .monthly, next: date(2027, 1, 5)),
                subscription(won(99_000), .yearly, next: date(2027, 3, 31))
            ],
            after: date(2026, 12, 29),
            calendar: calendar
        )
        XCTAssertEqual(ahead.months.count, 12)
        XCTAssertEqual(ahead.months.first?.month, try date(2027, 1, 1))
        XCTAssertEqual(ahead.months.last?.month, try date(2027, 12, 1))
        XCTAssertEqual(ahead.totals, [won(219_000)])
        XCTAssertEqual(ahead.costliestMonth, try date(2027, 3, 1))
        XCTAssertEqual(ahead.months.map(\.payments.count), [1, 1, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1])
    }

    func testNoMonthStandsOutWhenAllCostTheSameOrCurrenciesDiffer() throws {
        let monthly = try subscription(won(10_000), .monthly, next: date(2027, 1, 5))
        let dollars = try subscription(
            Money(minorUnits: 9_900, currency: .usd), .yearly, next: date(2027, 3, 31)
        )
        let today = try date(2026, 12, 29)
        XCTAssertNil(try YearAhead(subscriptions: [monthly], after: today, calendar: calendar).costliestMonth)
        let mixed = try YearAhead(subscriptions: [monthly, dollars], after: today, calendar: calendar)
        XCTAssertNil(mixed.costliestMonth)
        XCTAssertEqual(mixed.totals, [won(120_000), Money(minorUnits: 9_900, currency: .usd)])
        let none = try YearAhead(subscriptions: [], after: today, calendar: calendar)
        XCTAssertTrue(none.totals.isEmpty)
        XCTAssertNil(none.costliestMonth)
    }

    private func subscription(
        _ money: Money,
        _ cycle: BillingCycle,
        next: Date
    ) throws -> PlannedSubscription {
        PlannedSubscription(
            id: UUID(),
            name: "구독",
            category: .other,
            money: money,
            schedule: RenewalSchedule(cycle: cycle, startedAt: try date(2026, 1, 1), nextRenewalAt: next)
        )
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
