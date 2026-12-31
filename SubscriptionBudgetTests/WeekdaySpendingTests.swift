import XCTest
@testable import SubscriptionBudget

final class WeekdaySpendingTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        calendar.firstWeekday = 2
    }

    func testEachWeekdayIsAddedUpFromTheFirstDayOfTheWeek() throws {
        let week = try week([
            expense(9_999, day: 2),
            expense(10_000, day: 5), expense(5_000, day: 12), expense(6_001, day: 10, hour: 23),
            expense(9_999, day: 19)
        ])
        XCTAssertEqual(week.map(\.number), [2, 3, 4, 5, 6, 7, 1])
        XCTAssertEqual(week.map(\.expenseCount), [2, 0, 0, 0, 0, 1, 0])
        XCTAssertEqual(week.map(\.dayCount), [2, 2, 2, 2, 2, 2, 2])
        XCTAssertEqual(week[0].totals.map(\.minorUnits), [15_000])
        XCTAssertEqual(week[0].averages.map(\.minorUnits), [7_500])
        XCTAssertEqual(week[5].averages.map(\.minorUnits), [3_000])
        XCTAssertEqual(week[1].averages, [])
        let shares = week.map { WeekdaySpending.share(of: $0, in: week) }
        XCTAssertEqual(shares, [1, 0, 0, 0, 0, 6_001.0 / 15_000, 0])
    }

    func testDaysBeforeTheFirstRecordAreNotCounted() throws {
        let week = try week([expense(4_000, day: 14)])
        XCTAssertEqual(week.map(\.dayCount), [0, 0, 1, 1, 1, 1, 1])
        XCTAssertEqual(week[2].totals.map(\.minorUnits), [4_000])
        XCTAssertEqual(week[2].averages, [])
    }

    func testCurrenciesStayApartWithoutBars() throws {
        let week = try week([expense(4_000, day: 5), expense(999, .usd, day: 5), expense(1_000, day: 6)])
        XCTAssertEqual(week[0].totals.map(\.currency), [.krw, .usd])
        XCTAssertTrue(week.allSatisfy { WeekdaySpending.share(of: $0, in: week) == nil })
    }

    func testNothingIsShownWithoutRecordsInThePeriod() throws {
        XCTAssertEqual(try week([]), [])
        XCTAssertEqual(try week([expense(1_000, day: 19)]), [])
    }

    private func week(_ expenses: [ValidExpense]) throws -> [WeekdaySpending] {
        try WeekdaySpending.week(of: expenses, in: date(day: 5)..<date(day: 19), calendar: calendar)
    }

    private func expense(
        _ amount: Int, _ currency: Currency = .krw, day: Int, hour: Int = 0
    ) throws -> ValidExpense {
        ValidExpense(
            title: "점심",
            money: Money(minorUnits: amount, currency: currency),
            spentAt: try date(day: day, hour: hour),
            category: .food,
            note: ""
        )
    }

    private func date(day: Int, hour: Int = 0) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 1, day: day, hour: hour)))
    }
}
