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

    func testYearMessageListsMonthsAndSaysHowFarItGoes() throws {
        XCTAssertEqual(try yearMessage(year: 2026), """
        2026년 가계부 (3월 2일까지)

        전체: ₩14,000
        지출: ₩14,000

        식비: ₩9,000
        교통: ₩5,000

        1월: ₩9,000
        3월: ₩5,000
        """)
        XCTAssertEqual(try yearMessage(year: 2025), """
        2025년 가계부

        전체: ₩7,000
        지출: ₩7,000

        건강: ₩7,000

        12월: ₩7,000
        """)
        XCTAssertNil(try yearMessage(year: 2024))
    }

    private func yearMessage(year: Int) throws -> String? {
        let calendar = try seoulCalendar()
        func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
        }
        let today = try date(2026, 3, 2)
        let summary = try YearSummary(
            expenses: [
                DatedItem(date: date(2025, 12, 31), item: item(.health, 7_000, .krw)),
                DatedItem(date: date(2026, 1, 1), item: item(.food, 9_000, .krw)),
                DatedItem(date: date(2026, 3, 2), item: item(.transport, 5_000, .krw)),
                DatedItem(date: date(2026, 3, 3), item: item(.other, 1_000, .krw))
            ],
            subscriptions: [],
            yearOf: date(year, 6, 1),
            today: today,
            calendar: calendar
        )
        return SummaryMessage(
            summary: summary,
            year: try date(year, 6, 1),
            today: today,
            calendar: calendar,
            locale: Locale(identifier: "ko_KR")
        ).text
    }

    private func seoulCalendar() throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        return calendar
    }

    private func message(_ summary: MonthlySummary) throws -> String? {
        let calendar = try seoulCalendar()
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
