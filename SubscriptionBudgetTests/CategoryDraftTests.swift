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

    func testDraftStartsInTheWeekOnScreen() throws {
        calendar.firstWeekday = 1
        let today = try date(2027, 1, 1).addingTimeInterval(60)
        func day(_ week: Date) -> Date {
            ExpenseDraft(closestTo: today, in: .weekOfYear, of: week, calendar: calendar).spentAt
        }
        XCTAssertEqual(day(try date(2026, 12, 27)), today)
        XCTAssertEqual(day(try date(2027, 1, 2)), today)
        XCTAssertEqual(day(try date(2026, 12, 20)), try date(2026, 12, 26))
        XCTAssertEqual(day(try date(2027, 1, 6)), try date(2027, 1, 3))
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
