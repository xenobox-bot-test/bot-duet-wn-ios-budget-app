import XCTest
@testable import SubscriptionBudget

final class MonthlySummaryTests: XCTestCase {
    func testLevelsAtThresholds() {
        XCTAssertEqual(status(limit: 1_000, spent: 0).level, .within)
        XCTAssertEqual(status(limit: 1_000, spent: 799).level, .within)
        XCTAssertEqual(status(limit: 1_000, spent: 800).level, .near)
        XCTAssertEqual(status(limit: 1_000, spent: 1_000).level, .near)
        XCTAssertEqual(status(limit: 1_000, spent: 1_001).level, .exceeded)
    }

    func testDifferenceAndFraction() {
        let over = status(limit: 1_000, spent: 1_500)
        XCTAssertEqual(over.difference, Money(minorUnits: 500, currency: .krw))
        XCTAssertEqual(over.fractionUsed, 1.5, accuracy: 0.0001)
    }

    func testSummaryCombinesExpensesAndSubscriptions() throws {
        let summary = try MonthlySummary(
            expenses: [item(.food, 9_000), item(.entertainment, 5_000)],
            subscriptions: [item(.entertainment, 6_000)],
            limits: [limit(.entertainment, 10_000), limit(.housing, 50_000)]
        )
        XCTAssertEqual(summary.expenseTotals, [won(14_000)])
        XCTAssertEqual(summary.subscriptionTotals, [won(6_000)])
        XCTAssertEqual(summary.totals, [won(20_000)])
        XCTAssertEqual(summary.categories.map(\.category), [.food, .housing, .entertainment])
        XCTAssertNil(summary.categories[0].budget)
        XCTAssertEqual(summary.categories[1].budget?.spent, .zero(.krw))
        XCTAssertEqual(summary.categories(at: .exceeded).map(\.category), [.entertainment])
    }

    func testOtherCurrenciesAreReportedOutsideBudget() throws {
        let dollars = Money(minorUnits: 2_000, currency: .usd)
        let summary = try MonthlySummary(
            expenses: [item(.food, 3_000), SpendingItem(category: .food, money: dollars)],
            subscriptions: [],
            limits: [limit(.food, 10_000)]
        )
        let budget = try XCTUnwrap(summary.categories.first?.budget)
        XCTAssertEqual(budget.spent, won(3_000))
        XCTAssertEqual(budget.untracked, [dollars])
        XCTAssertEqual(summary.totals, [won(3_000), dollars])
    }

    func testSharesAddUpWithinOneCurrency() throws {
        let summary = try MonthlySummary(
            expenses: [item(.food, 6_650), item(.transport, 3_340)],
            subscriptions: [item(.entertainment, 10)],
            limits: [limit(.housing, 50_000)]
        )
        XCTAssertEqual(
            summary.categories.map { $0.shares.map(\.displayText) },
            [["전체의 67%"], [], ["전체의 33%"], ["전체의 1% 미만"]]
        )
    }

    func testAlmostEverythingIsNotCalledEverything() throws {
        let summary = try MonthlySummary(
            expenses: [item(.food, 9_990), item(.transport, 10)], subscriptions: [], limits: []
        )
        XCTAssertEqual(summary.categories.first?.shares.map(\.percent), [99])
        let single = try MonthlySummary(expenses: [item(.food, 10)], subscriptions: [], limits: [])
        XCTAssertEqual(single.categories.first?.shares.map(\.displayText), ["전체의 100%"])
    }

    func testSharesNameTheirCurrencyWhenThereAreMore() throws {
        let dollars = Money(minorUnits: 2_000, currency: .usd)
        let summary = try MonthlySummary(
            expenses: [
                item(.food, 3_000), item(.transport, 1_000),
                SpendingItem(category: .food, money: dollars)
            ],
            subscriptions: [],
            limits: []
        )
        XCTAssertEqual(
            summary.categories.map { $0.shares.map(\.displayText) },
            [["KRW의 75%", "USD의 100%"], ["KRW의 25%"]]
        )
    }

    func testEmptyMonthHasNoCategories() throws {
        let summary = try MonthlySummary(expenses: [], subscriptions: [], limits: [])
        XCTAssertTrue(summary.totals.isEmpty)
        XCTAssertTrue(summary.categories.isEmpty)
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }

    private func item(_ category: SpendingCategory, _ amount: Int) -> SpendingItem {
        SpendingItem(category: category, money: won(amount))
    }

    private func limit(_ category: SpendingCategory, _ amount: Int) -> BudgetLimit {
        BudgetLimit(category: category, limit: won(amount))
    }

    private func status(limit: Int, spent: Int) -> BudgetStatus {
        BudgetStatus(limit: won(limit), spent: won(spent), untracked: [])
    }
}
