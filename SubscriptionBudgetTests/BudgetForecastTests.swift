import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class BudgetForecastTests: XCTestCase {
    private var calendar: Calendar!
    private var container: ModelContainer!
    private var store: BudgetStore!

    override func setUpWithError() throws {
        calendar = try calendar(in: "Asia/Seoul")
        container = try AppStore.openInMemory()
        store = BudgetStore(context: container.mainContext)
    }

    func testForecastAddsTheNewAmountToRecordedSpending() throws {
        try setLimit(10_000)
        try spend(6_000, on: date(2026, 12, 3))
        try spend(9_000, on: date(2026, 11, 30))
        try spend(9_000, on: date(2027, 1, 1))
        try spend(9_000, on: date(2026, 12, 3), in: .transport)

        XCTAssertEqual(try forecast(1_999)?.level, .within)
        XCTAssertEqual(try forecast(2_000)?.level, .near)
        XCTAssertEqual(try forecast(4_000)?.level, .near)
        let exceeded = try XCTUnwrap(try forecast(4_500))
        XCTAssertEqual(exceeded.level, .exceeded)
        XCTAssertEqual(exceeded.difference, won(500))
    }

    func testEditedExpenseIsNotCountedTwice() throws {
        try setLimit(10_000)
        let edited = try spend(6_000, on: date(2026, 12, 3))
        try spend(3_000, on: date(2026, 12, 4))

        XCTAssertEqual(try forecast(6_000, replacing: edited)?.spent, won(9_000))
        XCTAssertEqual(try forecast(6_000)?.spent, won(15_000))
    }

    func testSubscriptionPaymentsCount() throws {
        try setLimit(10_000, at: date(2026, 1, 1))
        container.mainContext.insert(
            RecurringSubscription(
                name: "Meal",
                money: won(8_000),
                billingCycle: .monthly,
                startedAt: try date(2026, 10, 5),
                nextRenewalAt: try date(2026, 12, 5),
                category: .food,
                timeZone: calendar.timeZone
            )
        )
        try container.mainContext.save()

        XCTAssertEqual(try forecast(3_000)?.spent, won(11_000))
        XCTAssertEqual(try forecast(3_000, on: date(2026, 9, 25))?.spent, won(3_000))
    }

    func testLimitOfTheChosenMonthIsUsed() throws {
        try setLimit(1_000, at: date(2026, 11, 10))
        try setLimit(50_000, at: date(2026, 12, 10))

        XCTAssertEqual(try forecast(2_000, on: date(2026, 11, 20))?.level, .exceeded)
        XCTAssertEqual(try forecast(2_000, on: date(2026, 12, 20))?.level, .within)
    }

    func testTotalBudgetCountsEveryCategoryAndSubscription() throws {
        try store.setLimit(won(20_000), for: .total, at: date(2026, 1, 1), calendar: calendar)
        try spend(6_000, on: date(2026, 12, 3))
        let edited = try spend(5_000, on: date(2026, 12, 4), in: .transport)
        container.mainContext.insert(
            RecurringSubscription(
                name: "Music",
                money: won(4_000),
                billingCycle: .monthly,
                startedAt: try date(2026, 10, 5),
                nextRenewalAt: try date(2026, 12, 5),
                timeZone: calendar.timeZone
            )
        )
        try container.mainContext.save()

        let added = try store.forecast(
            saving: won(6_000), for: .total, on: date(2026, 12, 25), calendar: calendar
        )
        XCTAssertEqual(added?.spent, won(21_000))
        XCTAssertEqual(added?.level, .exceeded)
        let changed = try store.forecast(
            saving: won(1_000), for: .total, on: date(2026, 12, 25), replacing: edited, calendar: calendar
        )
        XCTAssertEqual(changed?.spent, won(11_000))
        XCTAssertNil(try forecast(6_000))

        let summary = try MonthlySummary(
            expenses: container.mainContext.fetch(FetchDescriptor<Expense>()),
            subscriptions: container.mainContext.fetch(FetchDescriptor<RecurringSubscription>()),
            budgets: container.mainContext.fetch(FetchDescriptor<CategoryBudget>()),
            monthOf: date(2026, 12, 25),
            calendar: calendar
        )
        XCTAssertEqual(summary.totalBudget?.spent, won(15_000))
        XCTAssertTrue(summary.categories.allSatisfy { $0.budget == nil })
        XCTAssertEqual(
            try store.averageSpending(for: .total, before: date(2027, 1, 5), calendar: calendar).map(\.money),
            [won((15_000 + 4_000 + 4_000) / 3)]
        )
    }

    func testMissingLimitAndOtherCurrencyHaveNoForecast() throws {
        XCTAssertNil(try forecast(5_000))
        try setLimit(1_000)
        XCTAssertNil(
            try store.forecast(
                saving: Money(minorUnits: 5_000, currency: .usd),
                for: .food,
                on: date(2026, 12, 25),
                calendar: calendar
            )
        )
    }

    func testMonthEdgeRecordedInAnotherZoneKeepsItsMonth() throws {
        try setLimit(10_000, at: date(2026, 1, 1))
        let lastEvening = try date(2026, 12, 31).addingTimeInterval(23.5 * 3_600)
        try spend(9_000, on: lastEvening)
        for zone in ["America/Los_Angeles", "Pacific/Kiritimati"] {
            calendar = try calendar(in: zone)
            XCTAssertEqual(try forecast(2_000, on: date(2026, 12, 25))?.spent, won(11_000), zone)
            XCTAssertEqual(try forecast(2_000, on: date(2027, 1, 5))?.spent, won(2_000), zone)
        }
    }

    func testForecastMatchesTheSummaryAfterSaving() throws {
        try setLimit(10_000)
        try spend(6_000, on: date(2026, 12, 3))
        let forecast = try XCTUnwrap(try forecast(4_500))
        try spend(4_500, on: date(2026, 12, 25))

        let context = container.mainContext
        let summary = try MonthlySummary(
            expenses: context.fetch(FetchDescriptor<Expense>()),
            subscriptions: context.fetch(FetchDescriptor<RecurringSubscription>()),
            budgets: context.fetch(FetchDescriptor<CategoryBudget>()),
            monthOf: date(2026, 12, 1),
            calendar: calendar
        )
        XCTAssertEqual(summary.categories(at: .exceeded).map(\.budget), [forecast])
    }

    func testAverageCoversTheThreeMonthsBeforeThisOne() throws {
        try spend(1_000, on: date(2026, 8, 31))
        try spend(3_000, on: date(2026, 9, 1))
        try spend(7_001, on: date(2026, 11, 30))
        try spend(50_000, on: date(2026, 12, 1))
        try spend(50_000, on: date(2026, 11, 2), in: .transport)

        let averages = try averages()
        XCTAssertEqual(averages.map(\.money), [won(3_333)])
        XCTAssertEqual(averages.map(\.monthCount), [3])
    }

    func testSuggestionsFillOnlyMissingLimits() throws {
        try setLimit(10_000)
        try spend(6_000, on: date(2026, 11, 3))
        try spend(3_000, on: date(2026, 9, 1), in: .transport)
        try spend(7_001, on: date(2026, 11, 30), in: .transport)
        try spend(2_000, on: date(2026, 11, 30), in: .health)

        let today = try date(2026, 12, 25)
        let suggestions = try store.limitSuggestions(before: today, calendar: calendar)
        XCTAssertEqual(suggestions.map(\.category), [.transport, .health])
        XCTAssertEqual(suggestions.map(\.limit), [won(4_000), won(2_000)])

        try store.setLimits(suggestions, at: today, calendar: calendar)
        let budgets = try container.mainContext.fetch(FetchDescriptor<CategoryBudget>())
        var limits: [String: Money] = [:]
        for budget in budgets {
            limits[budget.categoryCode] = try budget.limit()?.limit
        }
        XCTAssertEqual(limits, ["food": won(10_000), "transport": won(4_000), "health": won(2_000)])
        XCTAssertTrue(try store.limitSuggestions(before: today, calendar: calendar).isEmpty)
        let transport = try XCTUnwrap(budgets.first { $0.categoryCode == "transport" })
        XCTAssertNil(try transport.limit(inMonthOf: date(2026, 11, 1), calendar: calendar))
    }

    func testSuggestionsRoundUpToTheStepOfTheCurrency() {
        let dollars = Money(minorUnits: 1_201, currency: .usd)
        XCTAssertEqual(
            LimitSuggestion(category: .food, average: dollars).limit, Money(minorUnits: 1_300, currency: .usd)
        )
        XCTAssertEqual(LimitSuggestion(category: .food, average: won(3_000)).limit, won(3_000))
        XCTAssertEqual(LimitSuggestion(category: .food, average: won(1)).limit, won(1_000))
    }

    func testAverageStartsWithTheFirstMonthThatHasSpending() throws {
        XCTAssertTrue(try averages().isEmpty)
        try spend(4_000, on: date(2026, 11, 10))
        XCTAssertEqual(try averages().map(\.monthCount), [1])
        XCTAssertEqual(try averages().map(\.money), [won(4_000)])
        try spend(2_000, on: date(2026, 10, 10))
        XCTAssertEqual(try averages().map(\.monthCount), [2])
        XCTAssertEqual(try averages().map(\.money), [won(3_000)])
    }

    func testAverageCountsSubscriptionsAndKeepsCurrenciesApart() throws {
        container.mainContext.insert(
            RecurringSubscription(
                name: "Meal",
                money: Money(minorUnits: 900, currency: .usd),
                billingCycle: .monthly,
                startedAt: try date(2026, 10, 5),
                nextRenewalAt: try date(2026, 12, 5),
                category: .food,
                timeZone: calendar.timeZone
            )
        )
        try spend(6_000, on: date(2026, 9, 5))

        let averages = try averages()
        XCTAssertEqual(averages.map(\.money), [won(2_000), Money(minorUnits: 900, currency: .usd)])
        XCTAssertEqual(averages.map(\.monthCount), [3, 2])
    }

    private func averages() throws -> [AverageSpending] {
        try store.averageSpending(for: .food, before: date(2026, 12, 25), calendar: calendar)
    }

    private func forecast(
        _ amount: Int,
        on day: Date? = nil,
        replacing expense: Expense? = nil
    ) throws -> BudgetStatus? {
        try store.forecast(
            saving: won(amount),
            for: .food,
            on: day ?? date(2026, 12, 25),
            replacing: expense,
            calendar: calendar
        )
    }

    private func setLimit(_ amount: Int, at day: Date? = nil) throws {
        try store.setLimit(
            won(amount),
            for: .food,
            at: day ?? date(2026, 12, 1),
            calendar: calendar
        )
    }

    @discardableResult
    private func spend(
        _ amount: Int,
        on day: Date,
        in category: SpendingCategory = .food
    ) throws -> Expense {
        try ExpenseStore(context: container.mainContext).add(
            ValidExpense(title: "x", money: won(amount), spentAt: day, category: category, note: ""),
            calendar: calendar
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
