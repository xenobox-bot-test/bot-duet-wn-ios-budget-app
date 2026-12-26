import XCTest
@testable import SubscriptionBudget

@MainActor
final class CategoryRecordsTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = try calendar(in: "Asia/Seoul")
    }

    func testRecordsOfOneCategoryStartWithTheNewestExpense() throws {
        let records = try records(
            expenses: [
                expense("아침", .food, day: 3),
                expense("택시", .transport, day: 4),
                expense("저녁", .food, day: 20),
                expense("간식", .food, day: 20),
                expense("지난달", .food, month: 11, day: 30)
            ],
            subscriptions: [
                subscription("도시락", .food, day: 28),
                subscription("우유", .food, day: 2),
                subscription("음악", .entertainment, day: 5)
            ]
        )
        XCTAssertEqual(
            records.expenses(in: .food, calendar: calendar).map(\.title), ["간식", "저녁", "아침"]
        )
        XCTAssertEqual(records.payments(in: .food).map(\.name), ["우유", "도시락"])
        XCTAssertTrue(records.expenses(in: .housing, calendar: calendar).isEmpty)
        XCTAssertTrue(records.payments(in: .housing).isEmpty)
    }

    func testExpensesAreGroupedByTheirOwnDay() throws {
        let losAngeles = try calendar(in: "America/Los_Angeles")
        let lateEvening = try XCTUnwrap(
            losAngeles.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 23))
        )
        let abroad = Expense(
            title: "야식", money: won(700), spentAt: lateEvening, timeZone: losAngeles.timeZone
        )
        let days = try records(
            expenses: [
                expense("아침", .food, day: 3),
                expense("택시", .transport, day: 3),
                abroad,
                expense("지난달", .food, month: 11, day: 3)
            ],
            subscriptions: []
        ).expensesByDay(calendar: calendar)
        XCTAssertEqual(days.keys.sorted(), [3, 31])
        XCTAssertEqual(days[3]?.map(\.title), ["아침", "택시"])
        XCTAssertEqual(days[31]?.map(\.title), ["야식"])
    }

    func testRecordsAddUpToTheSummaryOfEachCategory() throws {
        let records = try records(
            expenses: [
                expense("점심", .food, day: 3),
                expense("해외", .food, day: 4, money: Money(minorUnits: 1_250, currency: .usd)),
                expense("택시", .transport, day: 4)
            ],
            subscriptions: [subscription("도시락", .food, day: 28), subscription("음악", .entertainment, day: 5)]
        )
        let summary = try MonthlySummary(
            records: records, budgets: [], monthOf: date(2026, 12, 1), calendar: calendar
        )
        XCTAssertEqual(summary.categories.map(\.category), [.food, .transport, .entertainment])
        for category in summary.categories {
            let expenses = try records.expenses(in: category.category, calendar: calendar).map { try $0.money() }
            let payments = records.payments(in: category.category).map(\.money)
            XCTAssertEqual(try SpendingCalculator.totalsByCurrency(of: expenses + payments), category.totals)
        }
    }

    func testLargestExpensesAreComparedWithinTheirCurrency() throws {
        let dollars = Money(minorUnits: 9_900, currency: .usd)
        let expenses = try [
            expense("커피", .food, day: 3, money: won(4_500)),
            expense("월세", .housing, day: 1, money: won(700_000)),
            expense("해외", .food, day: 4, money: dollars),
            expense("장보기", .food, day: 9, money: won(82_000)),
            expense("택시", .transport, day: 4, money: won(15_000)),
            expense("지난달", .food, month: 11, day: 30, money: won(900_000))
        ]
        let largest = try records(expenses: expenses, subscriptions: []).largestExpenses(calendar: calendar)
        XCTAssertEqual(largest.map(\.title), ["월세", "장보기", "택시"])

        let few = try records(expenses: Array(expenses.prefix(3)), subscriptions: [])
        XCTAssertTrue(few.largestExpenses(calendar: calendar).isEmpty)
    }

    func testAllowanceSharesWhatIsLeftOverTheRemainingDays() throws {
        XCTAssertEqual(try allowance(spent: 85_000, on: date(2026, 12, 25))?.money, won(2_142))
        XCTAssertEqual(try allowance(spent: 85_000, on: date(2026, 12, 25))?.days, 7)
        XCTAssertEqual(try allowance(spent: 0, on: date(2026, 12, 1))?.days, 31)
        let lastEvening = try date(2026, 12, 31).addingTimeInterval(23 * 3_600)
        XCTAssertEqual(try allowance(spent: 85_000, on: lastEvening)?.money, won(15_000))
        XCTAssertEqual(try allowance(spent: 85_000, on: lastEvening)?.days, 1)
    }

    func testAllowanceIsHiddenWhenNothingCanBeSpent() throws {
        XCTAssertNil(try allowance(spent: 100_000, on: date(2026, 12, 25)))
        XCTAssertNil(try allowance(spent: 120_000, on: date(2026, 12, 25)))
        XCTAssertNil(try allowance(spent: 99_999, on: date(2026, 12, 25)))
        XCTAssertNil(try allowance(spent: 0, on: date(2026, 11, 30)))
        XCTAssertNil(try allowance(spent: 0, on: date(2027, 1, 1)))
    }

    func testAllowanceCountsDaysAcrossAClockChange() throws {
        calendar = try calendar(in: "America/Los_Angeles")
        let allowance = try allowance(spent: 0, on: date(2027, 3, 13), monthOf: date(2027, 3, 1))
        XCTAssertEqual(allowance?.days, 19)
    }

    private func allowance(spent: Int, on today: Date, monthOf month: Date? = nil) throws -> DailyAllowance? {
        DailyAllowance(
            budget: BudgetStatus(limit: won(100_000), spent: won(spent), untracked: []),
            monthOf: try month ?? date(2026, 12, 1),
            today: today,
            calendar: calendar
        )
    }

    private func records(
        expenses: [Expense],
        subscriptions: [RecurringSubscription]
    ) throws -> MonthRecords {
        try MonthRecords(
            expenses: expenses,
            subscriptions: subscriptions,
            monthOf: date(2026, 12, 10),
            calendar: calendar
        )
    }

    private func expense(
        _ title: String,
        _ category: SpendingCategory,
        month: Int = 12,
        day: Int,
        money: Money = Money(minorUnits: 1_000, currency: .krw)
    ) throws -> Expense {
        Expense(
            title: title,
            money: money,
            spentAt: try date(2026, month, day),
            category: category,
            timeZone: calendar.timeZone
        )
    }

    private func subscription(
        _ name: String,
        _ category: SpendingCategory,
        day: Int
    ) throws -> RecurringSubscription {
        let start = try date(2026, 10, day)
        return RecurringSubscription(
            name: name,
            money: won(1_000),
            billingCycle: .monthly,
            startedAt: start,
            nextRenewalAt: start,
            category: category,
            timeZone: calendar.timeZone
        )
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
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
