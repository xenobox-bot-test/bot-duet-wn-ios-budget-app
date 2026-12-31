import XCTest
@testable import SubscriptionBudget

final class RecentPeriodsTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testMonthsGoBackFromTheCurrentOneAcrossTheYear() throws {
        XCTAssertEqual(
            RecentPeriods.starts(of: .month, endingAt: try day(2027, 2, 28), count: 4, calendar: calendar),
            [try day(2027, 2, 1), try day(2027, 1, 1), try day(2026, 12, 1), try day(2026, 11, 1)]
        )
    }

    func testYearsStartOnTheirFirstDay() throws {
        XCTAssertEqual(
            RecentPeriods.starts(of: .year, endingAt: try day(2026, 12, 29), count: 3, calendar: calendar),
            [try day(2026, 1, 1), try day(2025, 1, 1), try day(2024, 1, 1)]
        )
    }

    func testDaysGoBackAcrossALeapDay() throws {
        let noon = try day(2028, 3, 1).addingTimeInterval(12 * 60 * 60)
        XCTAssertEqual(
            RecentPeriods.starts(of: .day, endingAt: noon, count: 3, calendar: calendar),
            [try day(2028, 3, 1), try day(2028, 2, 29), try day(2028, 2, 28)]
        )
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
