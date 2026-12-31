import XCTest
@testable import SubscriptionBudget

final class WeekdayRecordsTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testOnlyThatWeekdayInThePeriodIsListedNewestFirst() throws {
        let expenses = try [
            expense("지난해", 2026, 12, 25), expense("새해", 2027, 1, 1), expense("토요일", 2027, 1, 2),
            expense("밤", 2027, 1, 8, hour: 23), expense("다음 해", 2028, 1, 7)
        ]
        let year = try date(2027, 1, 1)..<date(2028, 1, 1)
        XCTAssertEqual(
            expenses.spent(onWeekday: 6, in: year, calendar: calendar).map(\.title), ["밤", "새해"]
        )
        XCTAssertEqual(
            expenses.spent(onWeekday: 7, in: year, calendar: calendar).map(\.title), ["토요일"]
        )
        XCTAssertTrue(expenses.spent(onWeekday: 1, in: year, calendar: calendar).isEmpty)
    }

    private func expense(_ title: String, _ year: Int, _ month: Int, _ day: Int, hour: Int = 0) throws -> Expense {
        Expense(
            title: title,
            money: Money(minorUnits: 1_000, currency: .krw),
            spentAt: try date(year, month, day, hour: hour),
            category: .food,
            timeZone: calendar.timeZone
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }
}
