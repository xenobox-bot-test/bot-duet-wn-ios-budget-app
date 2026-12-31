import XCTest
@testable import SubscriptionBudget

final class TagSummaryTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testTripIsSpreadOverItsDaysAndCategories() throws {
        let summary = try XCTUnwrap(TagSummary(
            expenses: [
                spent(30_000, .food, 3, 2),
                spent(90_000, .transport, 2, 27),
                spent(1_000, .food, 2, 28),
                spent(400, .housing, 3, 1, .usd)
            ],
            calendar: calendar
        ))
        XCTAssertEqual(summary.firstDay, try date(2, 27))
        XCTAssertEqual(summary.lastDay, try date(3, 2))
        XCTAssertEqual(summary.dayCount, 4)
        XCTAssertEqual(
            summary.dailyAverage,
            [Money(minorUnits: 30_250, currency: .krw), Money(minorUnits: 100, currency: .usd)]
        )
        XCTAssertEqual(summary.categories.map(\.category), [.transport, .food, .housing])
        XCTAssertEqual(summary.categories[1].totals, [Money(minorUnits: 31_000, currency: .krw)])
    }

    func testAverageIsOnlyForMoreThanOneDayAndUpToAMonth() throws {
        let oneDay = try TagSummary(expenses: [spent(9_000, .food, 3, 2)], calendar: calendar)
        XCTAssertEqual(oneDay?.dayCount, 1)
        XCTAssertEqual(oneDay?.dailyAverage, [])
        let month = try TagSummary(
            expenses: [spent(3_100, .food, 1, 1), spent(3_100, .food, 1, 31)], calendar: calendar
        )
        XCTAssertEqual(month?.dailyAverage, [Money(minorUnits: 200, currency: .krw)])
        let longer = try TagSummary(
            expenses: [spent(3_100, .food, 1, 1), spent(3_100, .food, 2, 1)], calendar: calendar
        )
        XCTAssertEqual(longer?.dayCount, 32)
        XCTAssertEqual(longer?.dailyAverage, [])
    }

    func testNothingSpentHasNoSummary() throws {
        XCTAssertNil(try TagSummary(expenses: [], calendar: calendar))
    }

    private func spent(
        _ amount: Int, _ category: SpendingCategory, _ month: Int, _ day: Int, _ currency: Currency = .krw
    ) throws -> ValidExpense {
        ValidExpense(
            title: "여행",
            money: Money(minorUnits: amount, currency: currency),
            spentAt: try date(month, day).addingTimeInterval(TimeInterval(day * 60)),
            category: category,
            note: "#여행"
        )
    }

    private func date(_ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: month, day: day)))
    }
}
