import XCTest
@testable import SubscriptionBudget

final class NoSpendDaysTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testOnlyFinishedDaysCountAndTodayEndsTheStreak() throws {
        let quiet = try days(spent: [date(12, 1), date(12, 6).addingTimeInterval(86_399)], today: date(12, 10))
        XCTAssertEqual(quiet?.count, 7)
        XCTAssertEqual(quiet?.streak, 3)
        let spending = try days(spent: [date(12, 6), date(12, 10)], today: date(12, 10))
        XCTAssertEqual(spending?.count, 8)
        XCTAssertEqual(spending?.streak, 0)
    }

    func testDaysBeforeTheFirstRecordDoNotCount() throws {
        XCTAssertEqual(
            try days(spent: [date(12, 8)], since: date(12, 8), today: date(12, 10))?.count, 1
        )
        XCTAssertNil(try days(spent: [date(12, 10)], since: date(12, 10), today: date(12, 10)))
        XCTAssertNil(try days(spent: [], today: date(12, 1)))
    }

    func testPastMonthsCountEveryDayAndFutureMonthsNone() throws {
        let november = try days(spent: [date(11, 3), date(11, 30)], month: date(11, 5), today: date(12, 10))
        XCTAssertEqual(november?.count, 28)
        XCTAssertEqual(november?.streak, 0)
        XCTAssertNil(try days(spent: [], month: date(12, 1), today: date(11, 10)))
    }

    private func days(
        spent: [Date],
        since first: Date = .distantPast,
        month: Date? = nil,
        today: Date
    ) throws -> NoSpendDays? {
        NoSpendDays(spentOn: spent, since: first, monthOf: month ?? today, today: today, calendar: calendar)
    }

    private func date(_ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: month, day: day)))
    }
}
