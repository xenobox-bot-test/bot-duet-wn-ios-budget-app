import XCTest
@testable import SubscriptionBudget

final class DailyAverageTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testAverageCoversThirtyDaysBeforeTheDay() throws {
        let average = try average(
            of: [spent(900_000, 11, 30), spent(20_000, 12, 1), spent(10_000, 12, 30), spent(70_000, 12, 31)],
            before: date(12, 31).addingTimeInterval(60)
        )
        XCTAssertEqual(average?.days, 30)
        XCTAssertEqual(average?.totals, [Money(minorUnits: 1_000, currency: .krw)])
    }

    func testAverageStartsWithTheFirstRecord() throws {
        let expenses = try [spent(7_000, 12, 10), spent(3_500, 12, 12), spent(700, 12, 12, .usd)]
        let average = try average(of: expenses, before: date(12, 17))
        XCTAssertEqual(average?.days, 7)
        XCTAssertEqual(
            average?.totals, [Money(minorUnits: 1_500, currency: .krw), Money(minorUnits: 100, currency: .usd)]
        )
        XCTAssertNil(try self.average(of: expenses, before: date(12, 16)))
        XCTAssertNil(try self.average(of: expenses, before: date(12, 1)))
    }

    func testNothingSpentHasNoAverage() throws {
        XCTAssertNil(try average(of: [], before: date(12, 31)))
        XCTAssertNil(try average(of: [spent(5, 12, 1)], before: date(12, 31)))
        XCTAssertNil(try average(of: [spent(90_000, 6, 1)], before: date(12, 31)))
    }

    private func average(of expenses: [DatedAmount], before day: Date) throws -> DailyAverage? {
        DailyAverage(expenses: expenses, before: day, calendar: calendar)
    }

    private func spent(
        _ amount: Int, _ month: Int, _ day: Int, _ currency: Currency = .krw
    ) throws -> DatedAmount {
        DatedAmount(money: Money(minorUnits: amount, currency: currency), date: try date(month, day))
    }

    private func date(_ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: month, day: day)))
    }
}
