import XCTest
@testable import SubscriptionBudget

@MainActor
final class DaySpendingTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = try calendar(in: "Asia/Seoul")
    }

    func testOnlyTheExpensesOfThatDayAreAddedUp() throws {
        let expenses = [
            try expense(1_000, day: 25, hour: 23),
            try expense(2_000, day: 26, hour: 0),
            try expense(3_000, day: 26, hour: 23),
            try expense(1_250, .usd, day: 26, hour: 12),
            try expense(9_000, day: 27, hour: 0)
        ]
        let spending = try DaySpending(expenses: expenses, on: moment(26, 9), calendar: calendar)
        XCTAssertEqual(spending?.count, 3)
        XCTAssertEqual(
            spending?.totals,
            [Money(minorUnits: 5_000, currency: .krw), Money(minorUnits: 1_250, currency: .usd)]
        )
        XCTAssertEqual(
            expenses.spent(on: try moment(26, 9), calendar: calendar).map(\.amountMinorUnits),
            [2_000, 3_000, 1_250]
        )
        XCTAssertNil(try DaySpending(expenses: expenses, on: moment(24, 9), calendar: calendar))
    }

    func testAnExpenseRecordedAbroadKeepsItsOwnDay() throws {
        let honolulu = try calendar(in: "Pacific/Honolulu")
        let evening = try XCTUnwrap(
            honolulu.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 23))
        )
        let abroad = Expense(
            title: "x",
            money: Money(minorUnits: 700, currency: .krw),
            spentAt: evening,
            timeZone: honolulu.timeZone
        )
        XCTAssertEqual(try DaySpending(expenses: [abroad], on: moment(26, 0), calendar: calendar)?.count, 1)
        XCTAssertNil(try DaySpending(expenses: [abroad], on: moment(27, 18), calendar: calendar))
    }

    private func expense(_ amount: Int, _ currency: Currency = .krw, day: Int, hour: Int) throws -> Expense {
        Expense(
            title: "x",
            money: Money(minorUnits: amount, currency: currency),
            spentAt: try moment(day, hour),
            timeZone: calendar.timeZone
        )
    }

    private func moment(_ day: Int, _ hour: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour)))
    }

    private func calendar(in identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: identifier))
        return calendar
    }
}
