import XCTest
@testable import SubscriptionBudget

final class BudgetPlanTests: XCTestCase {
    func testCategoryLimitsAreComparedWithTheTotal() {
        let limits = [won(600_000), won(200_000)]
        XCTAssertEqual(BudgetPlan(total: won(1_000_000), categories: limits)?.balance, .unassigned(won(200_000)))
        XCTAssertEqual(BudgetPlan(total: won(800_000), categories: limits)?.balance, .unassigned(won(0)))
        XCTAssertEqual(BudgetPlan(total: won(700_000), categories: limits)?.balance, .exceeded(won(100_000)))
        XCTAssertEqual(BudgetPlan(total: won(700_000), categories: limits)?.categoryTotals, [won(800_000)])
    }

    func testNothingIsComparedAcrossCurrenciesOrWithoutATotal() throws {
        let dollars = Money(minorUnits: 5_000, currency: .usd)
        XCTAssertNil(BudgetPlan(total: won(1_000_000), categories: []))
        let unlimited = try XCTUnwrap(BudgetPlan(total: nil, categories: [won(600_000)]))
        XCTAssertEqual(unlimited.categoryTotals, [won(600_000)])
        XCTAssertNil(unlimited.balance)
        let mixed = try XCTUnwrap(BudgetPlan(total: won(1_000_000), categories: [won(600_000), dollars]))
        XCTAssertEqual(mixed.categoryTotals.count, 2)
        XCTAssertNil(mixed.balance)
        XCTAssertNil(try XCTUnwrap(BudgetPlan(total: won(1_000_000), categories: [dollars])).balance)
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }
}
