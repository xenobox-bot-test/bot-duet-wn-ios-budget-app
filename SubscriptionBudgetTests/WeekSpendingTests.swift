import XCTest
@testable import SubscriptionBudget

@MainActor
final class WeekSpendingTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        calendar.firstWeekday = 1
    }

    func testThisWeekIsComparedWithTheSameDaysOfLastWeek() throws {
        let expenses = try records()
        let week = try XCTUnwrap(spending(expenses, weekOf: day(2026, 12, 29)))
        XCTAssertEqual(week.expenses.map(\.amountMinorUnits), [3_000, 4_000])
        XCTAssertEqual(week.totals, [won(7_000)])
        XCTAssertEqual(week.differences, [won(5_000)])
        XCTAssertEqual(week.lastDay, try day(2026, 12, 22))
    }

    func testFinishedWeekIsComparedWithTheWholeWeekBefore() throws {
        let week = try XCTUnwrap(spending(records(), weekOf: day(2026, 12, 22)))
        XCTAssertEqual(week.totals, [won(2_500)])
        XCTAssertEqual(week.differences, [won(1_500)])
        XCTAssertNil(week.lastDay)
    }

    func testWeekWithNothingBeforeItHasNoComparison() throws {
        let week = try XCTUnwrap(spending(records(), weekOf: day(2026, 12, 14)))
        XCTAssertEqual(week.totals, [won(1_000)])
        XCTAssertEqual(week.differences, [])
        XCTAssertNil(try spending(records(), weekOf: day(2027, 1, 5)))
    }

    private func records() throws -> [Expense] {
        let records: [(amount: Int, date: Date)] = try [
            (1_000, day(2026, 12, 19)),
            (2_000, day(2026, 12, 20)),
            (500, day(2026, 12, 23)),
            (3_000, day(2026, 12, 27)),
            (4_000, day(2026, 12, 29)),
            (9_000, day(2026, 12, 30))
        ]
        return records.map { record in
            Expense(title: "x", money: won(record.amount), spentAt: record.date, timeZone: calendar.timeZone)
        }
    }

    private func spending(_ expenses: [Expense], weekOf date: Date) throws -> WeekSpending? {
        try WeekSpending(expenses: expenses, weekOf: date, today: day(2026, 12, 29), calendar: calendar)
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
