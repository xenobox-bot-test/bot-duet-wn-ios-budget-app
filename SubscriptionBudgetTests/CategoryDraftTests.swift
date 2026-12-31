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

    func testDraftStartsWithTheTagAndKeepsItForTheNextOne() throws {
        let year = try date(2026, 1, 1)..<date(2027, 1, 1)
        let lastDay = try date(2026, 8, 5)
        func draft(today: Date, lastDay: Date?) -> ExpenseDraft {
            ExpenseDraft(tag: "#제주", today: today, in: year, lastDay: lastDay)
        }
        let nextYear = try date(2027, 1, 1)
        XCTAssertEqual(draft(today: nextYear, lastDay: lastDay).spentAt, lastDay)
        XCTAssertEqual(draft(today: nextYear, lastDay: nil).spentAt, year.lowerBound)

        let today = try date(2026, 8, 9)
        var trip = draft(today: today, lastDay: lastDay)
        XCTAssertEqual(trip.spentAt, today)
        XCTAssertTrue(trip.isUntouched)
        trip.title = "렌터카"
        trip.amountText = "90000"
        XCTAssertFalse(trip.isUntouched)
        XCTAssertEqual(try trip.validated().note, "#제주")
        trip.note = "#제주 주유 포함"
        XCTAssertEqual(trip.next, draft(today: today, lastDay: lastDay))
        XCTAssertTrue(trip.next.isUntouched)
        XCTAssertEqual(ExpenseDraft(today: today).next.note, "")
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
