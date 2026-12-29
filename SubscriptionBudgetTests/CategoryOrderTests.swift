import XCTest
@testable import SubscriptionBudget

final class CategoryOrderTests: XCTestCase {
    func testWonComesBeforeOtherCurrenciesAndTiesKeepTheirPlace() throws {
        let summary = try MonthlySummary(
            expenses: [
                item(.food, 5_000, .krw), item(.food, 100, .usd),
                item(.housing, 500_000, .krw),
                item(.transport, 5_000, .krw), item(.transport, 900, .usd),
                item(.entertainment, 99_999, .usd),
                item(.other, 5_000, .krw), item(.other, 100, .usd)
            ],
            subscriptions: [],
            limits: [
                BudgetLimit(category: .health, limit: Money(minorUnits: 50_000, currency: .krw)),
                BudgetLimit(category: .productivity, limit: Money(minorUnits: 90_000, currency: .krw))
            ]
        )
        XCTAssertEqual(
            summary.categories.largestFirst().map(\.category),
            [.housing, .transport, .food, .other, .entertainment, .productivity, .health]
        )
        XCTAssertEqual([CategorySummary]().largestFirst(), [])
    }

    private func item(_ category: SpendingCategory, _ amount: Int, _ currency: Currency) -> SpendingItem {
        SpendingItem(category: category, money: Money(minorUnits: amount, currency: currency))
    }
}
