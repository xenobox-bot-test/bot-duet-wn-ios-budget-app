import XCTest
@testable import SubscriptionBudget

final class MonthComparisonTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = try calendar(in: "Asia/Seoul")
    }

    func testThisMonthIsComparedUpToTheSameDay() throws {
        let comparison = try XCTUnwrap(
            compare(
                [
                    expense(5_000, 11, 25, hour: 23),
                    expense(90_000, 11, 26),
                    expense(7_000, 12, 25, hour: 23),
                    expense(80_000, 12, 26),
                    expense(1_000, 10, 31)
                ],
                today: date(2026, 12, 25, hour: 9)
            )
        )
        XCTAssertEqual(comparison.differences, [won(2_000)])
        XCTAssertEqual(comparison.previousMonth, try date(2026, 11, 1))
        XCTAssertEqual(comparison.lastDay, try date(2026, 11, 25))
    }

    func testSubscriptionPaymentsCountOnlyOnceTheyAreDue() throws {
        let subscriptions = [try subscription(10_000, day: 10), try subscription(3_000, day: 28)]
        let expenses = [try expense(1_000, 11, 1)]
        let early = try compare(expenses, subscriptions, today: date(2026, 12, 5))
        XCTAssertEqual(early?.differences, [won(-1_000)])
        let later = try compare(expenses, subscriptions, today: date(2026, 12, 28))
        XCTAssertEqual(later?.differences, [won(-1_000)])
        let first = try compare([expense(500, 10, 5)], subscriptions, month: 10, today: date(2026, 12, 5))
        XCTAssertNil(first)
        let second = try compare([expense(500, 10, 5)], subscriptions, month: 11, today: date(2026, 12, 5))
        XCTAssertEqual(second?.differences, [won(-500)])
    }

    func testPastMonthAndLastDayCompareWholeMonths() throws {
        let expenses = [
            try expense(4_000, 10, 31), try expense(1_000, 11, 30), try expense(6_000, 12, 31)
        ]
        let past = try compare(expenses, month: 11, today: date(2026, 12, 5))
        XCTAssertEqual(past?.differences, [won(-3_000)])
        XCTAssertNil(past?.lastDay)
        let lastDay = try compare(expenses, today: date(2026, 12, 31, hour: 20))
        XCTAssertEqual(lastDay?.differences, [won(5_000)])
        XCTAssertNil(lastDay?.lastDay)
    }

    func testDayMissingFromAShorterMonthComparesTheWholeMonth() throws {
        let expenses = [try expense(2_000, 2, 28, year: 2027), try expense(2_000, 3, 1, year: 2027)]
        let comparison = try MonthComparison(
            expenses: expenses,
            subscriptions: [],
            monthOf: date(2027, 3, 1),
            today: date(2027, 3, 30),
            calendar: calendar
        )
        XCTAssertEqual(comparison?.differences, [won(0)])
        XCTAssertNil(comparison?.lastDay)
    }

    func testCurrenciesAreComparedApart() throws {
        let comparison = try compare(
            [
                expense(5_000, 11, 1),
                expense(1_250, 12, 1, currency: .usd),
                expense(300, 11, 2, currency: .eur),
                expense(300, 12, 2, currency: .eur)
            ],
            today: date(2026, 12, 25)
        )
        XCTAssertEqual(
            comparison?.differences,
            [won(-5_000), Money(minorUnits: 1_250, currency: .usd), .zero(.eur)]
        )
    }

    func testNothingToCompare() throws {
        XCTAssertNil(try compare([expense(5_000, 12, 1)], today: date(2026, 12, 25)))
        XCTAssertNil(try compare([expense(5_000, 11, 28)], today: date(2026, 12, 25)))
        XCTAssertNil(try compare([expense(5_000, 12, 1)], month: 1, year: 2027, today: date(2026, 12, 25)))
    }

    func testRecordsAreReadInTheirOwnTimeZone() throws {
        let losAngeles = try calendar(in: "America/Los_Angeles")
        let spentAt = try XCTUnwrap(
            losAngeles.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 1))
        )
        let edge = Expense(title: "x", money: won(3_000), spentAt: spentAt, timeZone: losAngeles.timeZone)
        let comparison = try MonthComparison(
            expenses: [edge],
            subscriptions: [],
            monthOf: date(2026, 12, 31, hour: 23),
            today: date(2026, 12, 31, hour: 23),
            calendar: calendar
        )
        XCTAssertEqual(comparison?.differences, [won(-3_000)])
    }

    func testOneCategoryIsComparedByItself() throws {
        let records: [(Int, Int, SpendingCategory)] = [
            (4_000, 11, .food), (1_000, 12, .food), (90_000, 11, .transport), (70_000, 12, .transport)
        ]
        let expenses = try records.map { amount, month, category in
            try Expense(
                title: "x",
                money: won(amount),
                spentAt: date(2026, month, 3),
                category: category,
                timeZone: calendar.timeZone
            )
        }
        let meals = RecurringSubscription(
            name: "x",
            money: won(500),
            billingCycle: .monthly,
            startedAt: try date(2026, 12, 2),
            nextRenewalAt: try date(2026, 12, 2),
            category: .food,
            timeZone: calendar.timeZone
        )
        func compare(_ category: SpendingCategory?) throws -> [Money]? {
            try MonthComparison(
                expenses: expenses,
                subscriptions: [meals, subscription(8_000, day: 1)],
                category: category,
                monthOf: date(2026, 12, 1),
                today: date(2026, 12, 25),
                calendar: calendar
            )?.differences
        }
        XCTAssertEqual(try compare(.food), [won(-2_500)])
        XCTAssertEqual(try compare(.transport), [won(-20_000)])
        XCTAssertNil(try compare(.housing))
        XCTAssertEqual(try compare(nil), [won(-22_500)])
    }

    private func compare(
        _ expenses: [DatedAmount],
        _ subscriptions: [RecurringSubscription] = [],
        month: Int = 12,
        year: Int = 2026,
        today: Date
    ) throws -> MonthComparison? {
        try MonthComparison(
            expenses: expenses,
            subscriptions: subscriptions.map { try $0.planned(in: calendar) },
            monthOf: date(year, month, 1),
            today: today,
            calendar: calendar
        )
    }

    private func expense(
        _ amount: Int,
        _ month: Int,
        _ day: Int,
        year: Int = 2026,
        hour: Int = 12,
        currency: Currency = .krw
    ) throws -> DatedAmount {
        DatedAmount(
            money: Money(minorUnits: amount, currency: currency),
            date: try date(year, month, day, hour: hour)
        )
    }

    private func subscription(_ amount: Int, day: Int) throws -> RecurringSubscription {
        let start = try date(2026, 10, day)
        return RecurringSubscription(
            name: "x",
            money: won(amount),
            billingCycle: .monthly,
            startedAt: start,
            nextRenewalAt: start,
            timeZone: calendar.timeZone
        )
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) throws -> Date {
        try XCTUnwrap(
            calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))
        )
    }

    private func calendar(in identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: identifier))
        return calendar
    }
}
