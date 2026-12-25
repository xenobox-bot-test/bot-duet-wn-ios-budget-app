import XCTest
@testable import SubscriptionBudget

final class SpendingCalculatorTests: XCTestCase {
    private var calculator: SpendingCalculator!
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calculator = SpendingCalculator(
            rates: try ExchangeRates(base: .krw, ratesToBase: [.usd: 1_400])
        )
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testEmptyTotalIsZero() throws {
        XCTAssertEqual(try calculator.total(of: [], in: .krw), .zero(.krw))
        XCTAssertEqual(try calculator.monthlyFixedTotal(of: [], in: .usd), .zero(.usd))
    }

    func testTotalConvertsMixedCurrencies() throws {
        let amounts = [
            Money(minorUnits: 10_000, currency: .krw),
            Money(minorUnits: 1_050, currency: .usd)
        ]
        XCTAssertEqual(
            try calculator.total(of: amounts, in: .krw),
            Money(minorUnits: 24_700, currency: .krw)
        )
    }

    func testMonthlyFixedTotalSpreadsYearlyCharges() throws {
        let charges = [
            RecurringCharge(money: Money(minorUnits: 17_000, currency: .krw), cycle: .monthly),
            RecurringCharge(money: Money(minorUnits: 120_000, currency: .krw), cycle: .yearly)
        ]
        XCTAssertEqual(
            try calculator.monthlyFixedTotal(of: charges, in: .krw),
            Money(minorUnits: 27_000, currency: .krw)
        )
    }

    func testMonthlyFixedTotalRoundsOnce() throws {
        let charge = RecurringCharge(money: Money(minorUnits: 6, currency: .krw), cycle: .yearly)
        XCTAssertEqual(
            try calculator.monthlyFixedTotal(of: [charge, charge], in: .krw),
            Money(minorUnits: 1, currency: .krw)
        )
    }

    func testMonthlyFixedTotalsStaySeparatedByCurrency() throws {
        let charges = [
            RecurringCharge(money: Money(minorUnits: 999, currency: .usd), cycle: .monthly),
            RecurringCharge(money: Money(minorUnits: 12_000, currency: .krw), cycle: .yearly)
        ]
        XCTAssertEqual(
            try SpendingCalculator.monthlyFixedTotalsByCurrency(of: charges),
            [Money(minorUnits: 1_000, currency: .krw), Money(minorUnits: 999, currency: .usd)]
        )
    }

    func testMonthTotalIncludesStartAndExcludesNextMonth() throws {
        let won = Money(minorUnits: 100, currency: .krw)
        let decemberStart = try date(2026, 12, 1)
        let januaryStart = try date(2027, 1, 1)
        let expenses = [
            DatedAmount(money: won, date: decemberStart.addingTimeInterval(-1)),
            DatedAmount(money: won, date: decemberStart),
            DatedAmount(money: won, date: januaryStart.addingTimeInterval(-1)),
            DatedAmount(money: won, date: januaryStart)
        ]
        XCTAssertEqual(
            try calculator.total(
                of: expenses,
                inMonthOf: date(2026, 12, 25),
                calendar: calendar,
                in: .krw
            ),
            Money(minorUnits: 200, currency: .krw)
        )
    }

    func testMissingRateSurfacesFromTotal() {
        let euros = [Money(minorUnits: 100, currency: .eur)]
        XCTAssertThrowsError(try calculator.total(of: euros, in: .krw)) { error in
            XCTAssertEqual(error as? ExchangeRateError, .missingRate(.eur))
        }
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
