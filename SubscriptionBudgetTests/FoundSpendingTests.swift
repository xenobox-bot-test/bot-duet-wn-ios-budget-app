import XCTest
@testable import SubscriptionBudget

final class FoundSpendingTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testAverageAndLatestDayOfWhatWasFound() throws {
        let found = try found([spent(4_500, on: 1), spent(5_000, on: 22), spent(4_600, on: 10)])
        XCTAssertEqual(found?.average, Money(minorUnits: 4_700, currency: .krw))
        XCTAssertEqual(found?.latest?.days, -3)
    }

    func testLaterDaysAreNotTheLatest() throws {
        XCTAssertEqual(try found([spent(1, on: 20), spent(1, on: 30)])?.latest?.days, -5)
        let planned = try found([spent(1, on: 26), spent(3, on: 30)])
        XCTAssertEqual(planned?.average.minorUnits, 2)
        XCTAssertNil(planned?.latest)
    }

    func testOneExpenseAndMixedCurrenciesHaveNoAverage() throws {
        XCTAssertNil(try found([]))
        XCTAssertNil(try found([spent(1_000, on: 1)]))
        XCTAssertNil(try found([spent(1_000, on: 1), spent(1_000, on: 2, .usd)]))
    }

    private func found(_ expenses: [DatedAmount]) throws -> FoundSpending? {
        FoundSpending(expenses: expenses, today: try date(25), calendar: calendar)
    }

    private func spent(_ amount: Int, on day: Int, _ currency: Currency = .krw) throws -> DatedAmount {
        DatedAmount(money: Money(minorUnits: amount, currency: currency), date: try date(day))
    }

    private func date(_ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: day)))
    }
}
