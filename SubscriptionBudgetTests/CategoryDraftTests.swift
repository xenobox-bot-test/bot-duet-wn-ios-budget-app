import XCTest
@testable import SubscriptionBudget

final class CategoryDraftTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testDraftStartsInTheCategoryAndMonthOnScreen() throws {
        let today = try date(2026, 3, 10).addingTimeInterval(60)
        func draft(_ month: Date) -> ExpenseDraft {
            ExpenseDraft(category: .food, monthOf: month, today: today, calendar: calendar)
        }
        XCTAssertEqual(draft(try date(2026, 3, 1)).category, .food)
        XCTAssertEqual(draft(try date(2026, 3, 31)).spentAt, today)
        XCTAssertEqual(draft(try date(2026, 2, 14)).spentAt, try date(2026, 2, 28))
        XCTAssertEqual(draft(try date(2024, 2, 1)).spentAt, try date(2024, 2, 29))
        XCTAssertEqual(draft(try date(2026, 4, 20)).spentAt, try date(2026, 4, 1))
        XCTAssertTrue(draft(today).isUntouched)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
