import XCTest
@testable import SubscriptionBudget

final class YearSavingTests: XCTestCase {
    private var calendar = Calendar(identifier: .gregorian)

    override func setUpWithError() throws {
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testOnlyFinishedMonthsWithRecordsAreAddedUp() throws {
        let income = try XCTUnwrap(MonthlyIncome(rawValue: "24312=1000000;24314=2000000"))
        let months = try [
            month(1, []), month(2, [won(400_000)]), month(3, [won(2_500_000)]), month(4, [won(1)])
        ]
        let saving = try XCTUnwrap(saving(months, income, today: date(4, 30)))
        XCTAssertEqual(saving.months.map(\.start), try [date(2, 1), date(3, 1)])
        XCTAssertEqual(saving.months.map(\.balance.isOverspent), [false, true])
        XCTAssertEqual(saving.months.map(\.balance.difference), [won(600_000), won(500_000)])
        XCTAssertEqual(saving.balance.difference, won(100_000))
        XCTAssertFalse(saving.balance.isOverspent)
        XCTAssertEqual(saving.balance.savedPercent, 3)
        XCTAssertEqual(try self.saving(months, income, today: date(5, 1))?.months.count, 3)
    }

    func testMonthsWithoutRatesAreLeftOutAndCounted() throws {
        let income = try XCTUnwrap(MonthlyIncome(rawValue: "24312=1000000"))
        let dollars = Money(minorUnits: 10_000, currency: .usd)
        let months = try [month(1, [won(1_200_000)]), month(2, [won(100_000), dollars])]
        let unknown = try XCTUnwrap(saving(months, income, today: date(3, 1)))
        XCTAssertEqual(unknown.months.count, 1)
        XCTAssertEqual(unknown.monthsWithoutRates, 1)
        XCTAssertTrue(unknown.balance.isOverspent)
        XCTAssertEqual(unknown.balance.difference, won(200_000))

        let rates = try XCTUnwrap(WonRates(rawValue: "USD=100000"))
        let known = try XCTUnwrap(saving(months, income, rates, today: date(3, 1)))
        XCTAssertEqual(known.monthsWithoutRates, 0)
        XCTAssertEqual(known.balance.difference, won(600_000))
    }

    func testNothingIsShownWithoutIncomeOrFinishedMonths() throws {
        let months = try [month(1, [won(1_000)])]
        let income = try XCTUnwrap(MonthlyIncome(rawValue: "24312=1000000"))
        XCTAssertNil(try saving(months, MonthlyIncome(), today: date(3, 1)))
        XCTAssertNil(try saving(months, income, today: date(1, 31)))
        XCTAssertNil(try saving([], income, today: date(3, 1)))
    }

    private func saving(
        _ months: [YearSummary.Month], _ income: MonthlyIncome, _ rates: WonRates = WonRates(), today: Date
    ) -> YearSaving? {
        YearSaving(months: months, income: income, rates: rates, today: today, calendar: calendar)
    }

    private func month(_ number: Int, _ totals: [Money]) throws -> YearSummary.Month {
        YearSummary.Month(start: try date(number, 1), totals: totals, categoryTotals: [:])
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }

    private func date(_ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 9)))
    }
}
