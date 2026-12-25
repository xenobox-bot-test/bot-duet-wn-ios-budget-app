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
