import XCTest
@testable import SubscriptionBudget

final class FixedCostByCategoryTests: XCTestCase {
    func testCategoriesAreSpreadOverMonthsAndTheLargestComesFirst() throws {
        let costs = try FixedCostByCategory(charges: [
            (.entertainment, charge(10_000, .monthly)),
            (.productivity, charge(360_000, .yearly)),
            (.entertainment, charge(30_000, .quarterly)),
            (.housing, charge(50_000, .monthly))
        ])
        XCTAssertEqual(costs.categories.map(\.category), [.housing, .productivity, .entertainment])
        XCTAssertEqual(
            costs.categories.map(\.totals),
            [[won(50_000)], [won(30_000)], [won(20_000)]]
        )
        XCTAssertEqual(costs.categories.map { $0.shares.map(\.percent) }, [[50], [30], [20]])
    }

    func testCurrenciesAreKeptApart() throws {
        let costs = try FixedCostByCategory(charges: [
            (.other, RecurringCharge(money: dollars(900), cycle: .monthly)),
            (.food, RecurringCharge(money: dollars(1_800), cycle: .monthly)),
            (.food, charge(5_000, .monthly)),
            (.health, charge(5_000, .monthly))
        ])
        XCTAssertEqual(costs.categories.map(\.category), [.food, .health, .other])
        XCTAssertEqual(costs.categories.first?.totals, [won(5_000), dollars(1_800)])
        XCTAssertEqual(costs.categories.first?.shares.map(\.percent), [50, 67])
        XCTAssertEqual(costs.categories.last?.totals, [dollars(900)])
    }

    func testNothingIsListedWithoutSubscriptions() throws {
        XCTAssertEqual(try FixedCostByCategory(charges: []).categories, [])
    }

    private func charge(_ amount: Int, _ cycle: BillingCycle) -> RecurringCharge {
        RecurringCharge(money: won(amount), cycle: cycle)
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }

    private func dollars(_ cents: Int) -> Money {
        Money(minorUnits: cents, currency: .usd)
    }
}
