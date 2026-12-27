import XCTest
@testable import SubscriptionBudget

final class MonthForecastTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testForecastKeepsThePaceAndAddsEveryPayment() throws {
        let forecast = try forecast(
            [
                spent(9_999, on: date(11, 30)),
                spent(60_000, on: date(12, 1)),
                spent(40_000, on: date(12, 10).addingTimeInterval(86_399)),
                spent(9_999, on: date(12, 11))
            ],
            payments: [Money(minorUnits: 17_000, currency: .krw), Money(minorUnits: 999, currency: .usd)],
            today: date(12, 10)
        )
        XCTAssertEqual(
            forecast?.totals,
            [Money(minorUnits: 327_000, currency: .krw), Money(minorUnits: 999, currency: .usd)]
        )
    }

    func testForecastNeedsAWeekAndRecordsInTheCurrentMonth() throws {
        let expenses = [try spent(7_000, on: date(12, 1))]
        XCTAssertNil(try forecast(expenses, today: date(12, 6)))
        XCTAssertEqual(
            try forecast(expenses, today: date(12, 7))?.totals, [Money(minorUnits: 31_000, currency: .krw)]
        )
        XCTAssertNotNil(try forecast(expenses, today: date(12, 30)))
        XCTAssertNil(try forecast(expenses, today: date(12, 31)))
        XCTAssertNil(try forecast([], today: date(12, 10)))
        XCTAssertNil(try forecast(expenses, month: date(11, 1), today: date(12, 10)))
    }

    func testExcessNeedsTheSameCurrencyAndABudgetThatStillHolds() throws {
        let pace = try XCTUnwrap(try forecast([spent(100_000, on: date(12, 1))], today: date(12, 10)))
        func excess(limit: Int, _ currency: Currency = .krw) -> Int? {
            let budget = BudgetStatus(
                limit: Money(minorUnits: limit, currency: currency),
                spent: Money(minorUnits: currency == .krw ? 100_000 : 0, currency: currency),
                untracked: []
            )
            return pace.excess(over: budget)?.minorUnits
        }
        XCTAssertEqual(excess(limit: 300_000), 10_000)
        XCTAssertNil(excess(limit: 310_000))
        XCTAssertNil(excess(limit: 99_999))
        XCTAssertEqual(excess(limit: 100_000), 210_000)
        XCTAssertNil(excess(limit: 1, .usd))
    }

    @MainActor
    func testCategoryForecastLeavesOutOtherCategories() throws {
        let day = try date(12, 1)
        let expenses = [(10_000, SpendingCategory.food), (70_000, .transport)].map { amount, category in
            Expense(
                title: "x",
                money: Money(minorUnits: amount, currency: .krw),
                spentAt: day,
                category: category,
                timeZone: calendar.timeZone
            )
        }
        let subscription = RecurringSubscription(
            name: "Meal",
            money: Money(minorUnits: 5_000, currency: .krw),
            billingCycle: .monthly,
            startedAt: day,
            nextRenewalAt: day,
            category: .food,
            timeZone: calendar.timeZone
        )
        let today = try date(12, 10)
        let records = try MonthRecords(
            expenses: expenses, subscriptions: [subscription], monthOf: today, calendar: calendar
        )
        func total(_ category: SpendingCategory?) throws -> Int? {
            try MonthForecast(
                records: records, category: category, monthOf: today, today: today, calendar: calendar
            )?.totals.first?.minorUnits
        }
        XCTAssertEqual(try total(.food), 36_000)
        XCTAssertEqual(try total(.transport), 217_000)
        XCTAssertEqual(try total(nil), 253_000)
        XCTAssertNil(try total(.health))
    }

    func testHugeAmountsGiveNoForecast() throws {
        XCTAssertNil(try forecast([spent(Int.max, on: date(12, 1))], today: date(12, 10)))
    }

    private func forecast(
        _ expenses: [DatedAmount],
        payments: [Money] = [],
        month: Date? = nil,
        today: Date
    ) throws -> MonthForecast? {
        try MonthForecast(
            expenses: expenses,
            payments: payments,
            monthOf: month ?? today,
            today: today,
            calendar: calendar
        )
    }

    private func spent(_ amount: Int, on date: Date) -> DatedAmount {
        DatedAmount(money: Money(minorUnits: amount, currency: .krw), date: date)
    }

    private func date(_ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: month, day: day)))
    }
}
