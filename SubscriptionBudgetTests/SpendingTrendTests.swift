import XCTest
@testable import SubscriptionBudget

@MainActor
final class SpendingTrendTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = try calendar(in: "Asia/Seoul")
    }

    func testMonthsAreSeparatedByKindAndCurrency() throws {
        let trend = try trend(
            expenses: [
                expense(1_000, .krw, 2026, 7, 1),
                expense(2_000, .krw, 2026, 12, 31),
                expense(3_000, .krw, 2026, 12, 1),
                expense(550, .usd, 2026, 12, 2),
                expense(9_999, .krw, 2026, 6, 30),
                expense(9_999, .krw, 2027, 1, 1)
            ],
            subscriptions: [subscription(start: (2026, 10, 31))]
        )

        XCTAssertEqual(trend.months.map(\.start), try (7...12).map { try date(2026, $0, 1) })
        XCTAssertEqual(
            trend.months.map { $0.expenses(in: .krw).minorUnits },
            [1_000, 0, 0, 0, 0, 5_000]
        )
        XCTAssertEqual(
            trend.months.map { $0.subscriptions(in: .krw).minorUnits },
            [0, 0, 0, 10_900, 10_900, 10_900]
        )
        XCTAssertEqual(trend.months.last?.expenses(in: .usd).minorUnits, 550)
        XCTAssertEqual(trend.months.last?.subscriptions(in: .usd), .zero(.usd))
        XCTAssertEqual(trend.currencies, [.krw, .usd])
    }

    func testEveryMonthMatchesItsSummary() throws {
        let expenses = try (1...40).map { day in
            Expense(
                title: "x",
                money: Money(minorUnits: day * 100, currency: day % 3 == 0 ? .usd : .krw),
                spentAt: try date(2026, 11, 1).addingTimeInterval(Double(day) * 86_400),
                timeZone: calendar.timeZone
            )
        }
        let subscriptions = [try subscription(start: (2026, 9, 15))]
        subscriptions[0].setTerms(
            money: Money(minorUnits: 799, currency: .usd),
            billingCycle: .monthly,
            nextRenewalAt: try date(2026, 12, 15),
            at: try date(2026, 12, 1),
            calendar: calendar,
            rewritingHistory: false
        )
        for zone in ["Asia/Seoul", "America/Los_Angeles"] {
            calendar = try calendar(in: zone)
            let trend = try trend(expenses: expenses, subscriptions: subscriptions)
            for month in trend.months {
                let summary = try MonthlySummary(
                    expenses: expenses,
                    subscriptions: subscriptions,
                    budgets: [],
                    monthOf: month.start,
                    calendar: calendar
                )
                XCTAssertEqual(month.expenseTotals, summary.expenseTotals, zone)
                XCTAssertEqual(month.subscriptionTotals, summary.subscriptionTotals, zone)
            }
        }
    }

    func testNoRecordsMeansNoCurrency() throws {
        let trend = try trend(expenses: [], subscriptions: [])
        XCTAssertEqual(trend.months.count, 6)
        XCTAssertEqual(trend.currencies, [])
    }

    private func trend(
        expenses: [Expense],
        subscriptions: [RecurringSubscription]
    ) throws -> SpendingTrend {
        try SpendingTrend(
            expenses: expenses,
            subscriptions: subscriptions,
            endingAt: date(2026, 12, 25),
            calendar: calendar
        )
    }

    private func expense(
        _ amount: Int,
        _ currency: Currency,
        _ year: Int,
        _ month: Int,
        _ day: Int
    ) throws -> Expense {
        Expense(
            title: "x",
            money: Money(minorUnits: amount, currency: currency),
            spentAt: try date(year, month, day),
            timeZone: calendar.timeZone
        )
    }

    private func subscription(start: (Int, Int, Int)) throws -> RecurringSubscription {
        let start = try date(start.0, start.1, start.2)
        return RecurringSubscription(
            name: "Music",
            money: Money(minorUnits: 10_900, currency: .krw),
            billingCycle: .monthly,
            startedAt: start,
            nextRenewalAt: start,
            timeZone: calendar.timeZone
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    private func calendar(in identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: identifier))
        return calendar
    }
}
