import XCTest
@testable import SubscriptionBudget

final class DayDistanceTests: XCTestCase {
    func testDistanceCountsCalendarDays() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        func date(_ month: Int, _ day: Int, _ hour: Int) throws -> Date {
            try XCTUnwrap(
                calendar.date(from: DateComponents(year: 2028, month: month, day: day, hour: hour))
            )
        }
        func text(to end: Date) throws -> String {
            DayDistance(from: try date(2, 28, 23), to: end, calendar: calendar).displayText
        }
        XCTAssertEqual(try text(to: date(2, 28, 0)), "오늘")
        XCTAssertEqual(try text(to: date(2, 29, 0)), "내일")
        XCTAssertEqual(try text(to: date(3, 1, 23)), "2일 뒤")
        XCTAssertEqual(try text(to: date(2, 27, 23)), "1일 전")
    }

    func testClockChangeDoesNotLoseADay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: 3, day: 13)))
        let end = try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: 3, day: 15)))
        XCTAssertEqual(DayDistance(from: start, to: end, calendar: calendar).days, 2)
    }
}
