import XCTest
@testable import SubscriptionBudget

@MainActor
final class YearSummaryTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testCurrentYearStopsAtToday() throws {
        let summary = try summary(
            expenses: [
                expense(9_999, on: date(2025, 12, 31)),
                expense(1_000, on: date(2026, 1, 1)),
                expense(2_000, .health, on: date(2026, 3, 10).addingTimeInterval(86_399)),
                expense(9_999, on: date(2026, 3, 11))
            ],
            year: date(2026, 8, 1),
            today: date(2026, 3, 10)
        )

        XCTAssertEqual(summary.expenseTotals, [won(3_000)])
        XCTAssertEqual(summary.subscriptionTotals, [won(20_000)])
        XCTAssertEqual(summary.totals, [won(23_000)])
        XCTAssertEqual(summary.months.map(\.start), try (1...3).map { try date(2026, $0, 1) })
        XCTAssertEqual(summary.months.map(\.totals), [[won(11_000)], [won(10_000)], [won(2_000)]])
        XCTAssertEqual(
            Dictionary(uniqueKeysWithValues: summary.categories.map { ($0.category, $0.totals) }),
            [.food: [won(1_000)], .health: [won(2_000)], .other: [won(20_000)]]
        )
        XCTAssertEqual(summary.months.map { summary.share(of: $0) }, [1, 10.0 / 11, 2.0 / 11])
    }

    func testOneCategoryCountsOnlyItsRecordsAndPayments() throws {
        func year(of category: SpendingCategory) throws -> YearSummary {
            try YearSummary(
                expenses: [
                    expense(1_000, on: date(2026, 1, 1)),
                    expense(2_000, .health, on: date(2026, 3, 10)),
                    expense(500, .other, on: date(2026, 2, 1)),
                    expense(9_999, .other, on: date(2025, 12, 31))
                ],
                subscriptions: [subscription()],
                category: category,
                yearOf: date(2026, 1, 1),
                today: date(2026, 3, 10),
                calendar: calendar
            )
        }
        let other = try year(of: .other)
        XCTAssertEqual(other.totals, [won(20_500)])
        XCTAssertEqual(other.months.map(\.totals), [[won(10_000)], [won(10_500)], []])
        XCTAssertEqual(try year(of: .food).totals, [won(1_000)])
        XCTAssertEqual(try year(of: .housing).totals, [])
    }

    func testFileHasAColumnForEachMonthAndEndsWithTheTotal() throws {
        let summary = try summary(
            expenses: [
                expense(1_000, on: date(2026, 1, 1)),
                expense(2_000, on: date(2026, 3, 9)),
                Expense(
                    title: "x",
                    money: Money(minorUnits: 1_250, currency: .usd),
                    spentAt: date(2026, 2, 3),
                    category: .food,
                    timeZone: calendar.timeZone
                )
            ],
            year: date(2026, 1, 1),
            today: date(2026, 3, 10)
        )
        let file = CSVExporter(calendar: calendar).year(summary) { $0.rawValue }
        XCTAssertEqual(file.header, ["분류", "통화", "2026-01", "2026-02", "2026-03", "합계"])
        XCTAssertEqual(
            file.rows,
            [
                ["food", "KRW", "1000", "0", "2000", "3000"],
                ["food", "USD", "0.00", "12.50", "0.00", "12.50"],
                ["other", "KRW", "10000", "10000", "0", "20000"],
                ["전체", "KRW", "11000", "10000", "2000", "23000"],
                ["전체", "USD", "0.00", "12.50", "0.00", "12.50"]
            ]
        )
    }

    func testAverageCountsFinishedMonthsSinceTheFirstRecord() throws {
        let expenses = [
            try expense(4_000, on: date(2026, 3, 5)),
            try expense(2_000, on: date(2026, 5, 31)),
            try expense(90_000, on: date(2026, 6, 1))
        ]
        func average(today: Date) throws -> YearSummary.Average? {
            try YearSummary(
                expenses: expenses, subscriptions: [], yearOf: today, today: today, calendar: calendar
            ).average
        }
        let june = try average(today: date(2026, 6, 10))
        XCTAssertEqual(june, YearSummary.Average(monthCount: 3, totals: [won(2_000)]))
        let lastDay = try average(today: date(2026, 6, 30))
        XCTAssertEqual(lastDay, YearSummary.Average(monthCount: 4, totals: [won(24_000)]))
        XCTAssertNil(try average(today: date(2026, 4, 20)))
        XCTAssertNil(try average(today: date(2026, 2, 20)))
    }

    func testBusiestWeekdayNeedsOneCurrencyAndNoTie() throws {
        func busiest(_ expenses: [Expense]) throws -> YearSummary.Weekday? {
            try summary(expenses: expenses, year: date(2026, 1, 1), today: date(2026, 3, 10)).busiestWeekday
        }
        let saturdays = [
            try expense(3_000, on: date(2026, 1, 3)),
            try expense(4_000, on: date(2026, 1, 10).addingTimeInterval(86_399))
        ]
        let sunday = try expense(6_000, on: date(2026, 1, 11))
        let future = try expense(90_000, on: date(2026, 3, 15))
        XCTAssertEqual(
            try busiest(saturdays + [sunday, future]),
            YearSummary.Weekday(number: 7, money: won(7_000))
        )
        XCTAssertNil(try busiest(saturdays))
        XCTAssertNil(try busiest([]))
        XCTAssertNil(try busiest(saturdays + [sunday, expense(1_000, on: date(2026, 1, 18))]))
        let foreign = try Expense(
            title: "x",
            money: Money(minorUnits: 500, currency: .usd),
            spentAt: date(2026, 1, 5),
            category: .food,
            timeZone: calendar.timeZone
        )
        XCTAssertNil(try busiest(saturdays + [sunday, foreign]))
    }

    func testYearIsComparedWithTheSameDaysOfTheYearBefore() throws {
        let expenses = [
            try expense(5_000, on: date(2025, 1, 20)),
            try expense(2_000, on: date(2025, 3, 10).addingTimeInterval(86_399)),
            try expense(90_000, on: date(2025, 3, 11)),
            try expense(4_000, on: date(2026, 2, 1)),
            try expense(90_000, on: date(2026, 3, 11))
        ]
        func comparison(
            _ expenses: [Expense], year: Int, today: Date
        ) throws -> YearComparison? {
            try YearComparison(
                expenses: expenses, subscriptions: [], yearOf: date(year, 1, 1), today: today, calendar: calendar
            )
        }
        let march = try XCTUnwrap(comparison(expenses, year: 2026, today: date(2026, 3, 10)))
        XCTAssertEqual(march.differences, [won(-3_000)])
        XCTAssertEqual(march.lastDay, try date(2025, 3, 10))

        let lastDay = try XCTUnwrap(comparison(expenses, year: 2026, today: date(2026, 12, 31)))
        XCTAssertEqual(lastDay.differences, [won(-3_000)])
        XCTAssertNil(lastDay.lastDay)
        XCTAssertEqual(lastDay.previousYear, try date(2025, 1, 1))

        let later = try XCTUnwrap(comparison(expenses, year: 2026, today: date(2027, 5, 1)))
        XCTAssertEqual(later, lastDay)
        XCTAssertNil(try comparison(expenses, year: 2025, today: date(2026, 3, 10)))
        XCTAssertNil(try comparison(Array(expenses.dropFirst()), year: 2026, today: date(2026, 3, 10)))
        XCTAssertNil(try comparison([], year: 2026, today: date(2026, 3, 10)))
    }

    func testPastYearMatchesItsMonths() throws {
        let expenses = try (0..<60).map { try expense(100 + $0, on: date(2024, 1, 1 + $0 * 6)) }
        let subscription = try subscription()
        let summary = try YearSummary(
            expenses: expenses,
            subscriptions: [subscription],
            yearOf: date(2024, 5, 1),
            today: date(2026, 3, 10),
            calendar: calendar
        )

        XCTAssertEqual(summary.months.count, 12)
        for month in summary.months {
            let monthly = try MonthlySummary(
                expenses: expenses,
                subscriptions: [subscription],
                budgets: [],
                monthOf: month.start,
                calendar: calendar
            )
            XCTAssertEqual(month.totals, monthly.totals)
        }
        XCTAssertEqual(
            summary.totals,
            try SpendingCalculator.totalsByCurrency(of: summary.months.flatMap(\.totals))
        )
    }

    func testYearsWithoutRecordsAreEmpty() throws {
        let future = try summary(expenses: [], year: date(2027, 1, 1), today: date(2026, 3, 10))
        XCTAssertTrue(future.months.isEmpty)
        XCTAssertTrue(future.totals.isEmpty)
        let past = try summary(expenses: [], year: date(2020, 1, 1), today: date(2026, 3, 10))
        XCTAssertEqual(past.months.count, 12)
        XCTAssertTrue(past.totals.isEmpty)
        XCTAssertNil(past.share(of: past.months[0]))
    }

    private func summary(expenses: [Expense], year: Date, today: Date) throws -> YearSummary {
        try YearSummary(
            expenses: expenses,
            subscriptions: [subscription()],
            yearOf: year,
            today: today,
            calendar: calendar
        )
    }

    private func expense(
        _ amount: Int,
        _ category: SpendingCategory = .food,
        on day: Date
    ) -> Expense {
        Expense(title: "x", money: won(amount), spentAt: day, category: category, timeZone: calendar.timeZone)
    }

    private func subscription() throws -> RecurringSubscription {
        let start = try date(2024, 2, 25)
        return RecurringSubscription(
            name: "Music",
            money: won(10_000),
            billingCycle: .monthly,
            startedAt: start,
            nextRenewalAt: start,
            timeZone: calendar.timeZone
        )
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
