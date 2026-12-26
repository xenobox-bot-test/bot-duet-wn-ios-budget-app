import XCTest
@testable import SubscriptionBudget

final class SummaryMessageTests: XCTestCase {
    func testMessageListsTotalsAndCategoriesWithSpending() throws {
        let summary = try MonthlySummary(
            expenses: [
                item(.food, 85_000, .krw), item(.food, 12_345, .usd), item(.transport, 54_000, .krw)
            ],
            subscriptions: [item(.entertainment, 10_900, .krw)],
            limits: [BudgetLimit(category: .housing, limit: Money(minorUnits: 500_000, currency: .krw))]
        )
        XCTAssertEqual(try message(summary), """
        2026년 12월 가계부

        전체: ₩149,900 + US$123.45
        지출: ₩139,000 + US$123.45
        구독 결제: ₩10,900

        식비: ₩85,000 + US$123.45
        교통: ₩54,000
        여가: ₩10,900
        """)
    }

    func testMessageLeavesOutWhatWasNotSpent() throws {
        let summary = try MonthlySummary(
            expenses: [item(.food, 9_000, .krw)], subscriptions: [], limits: []
        )
        XCTAssertEqual(try message(summary), """
        2026년 12월 가계부

        전체: ₩9,000
        지출: ₩9,000

        식비: ₩9,000
        """)
    }

    func testEmptyMonthHasNothingToSend() throws {
        XCTAssertNil(try message(MonthlySummary(expenses: [], subscriptions: [], limits: [])))
    }

    private func message(_ summary: MonthlySummary) throws -> String? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        return SummaryMessage(
            summary: summary,
            month: try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12))),
            calendar: calendar,
            locale: Locale(identifier: "ko_KR")
        ).text
    }

    private func item(_ category: SpendingCategory, _ amount: Int, _ currency: Currency) -> SpendingItem {
        SpendingItem(category: category, money: Money(minorUnits: amount, currency: currency))
    }
}
