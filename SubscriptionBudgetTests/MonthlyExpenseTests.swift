import XCTest
@testable import SubscriptionBudget

@MainActor
final class MonthlyExpenseTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testSameAmountInThreeMonthsInARowIsFound() throws {
        let gym = try [10, 11, 12].map { try expense("Gym", 50_000, $0, 5) }
        let rent = try [9, 10, 11].map { try expense("월세", 500_000, $0, 30) }
        XCTAssertEqual(suggest(gym + rent).map(\.latest.title), ["월세", "Gym"])
        XCTAssertEqual(suggest(gym + rent, excluding: [" gym"]).map(\.latest.title), ["월세"])
        XCTAssertEqual(suggest(gym + rent, excluding: ["GYM", "월세"]), [])
    }

    func testOtherRhythmsAndAmountsAreNotFound() throws {
        let gym = try [10, 11, 12].map { try expense("Gym", 50_000, $0, 5) }
        XCTAssertEqual(suggest(Array(gym.dropFirst())), [])
        XCTAssertEqual(suggest([gym[1], gym[2], try expense("Gym", 49_000, 10, 5)]), [])
        let extra = try expense("Gym", 50_000, 11, 20)
        XCTAssertEqual(suggest(gym + [extra]), [])
        XCTAssertEqual(suggest([gym[1], gym[2], try expense("Gym", 50_000, 9, 5)]), [])
        XCTAssertEqual(suggest([gym[0], gym[1], try expense("Gym", 50_000, 12, 26)]), [])
        XCTAssertEqual(suggest(try [8, 9, 10].map { try expense("Gym", 50_000, $0, 5) }), [])
    }

    func testDraftStartsAtTheNextPaymentSoThatNothingIsCountedTwice() throws {
        let locale = Locale(identifier: "ko_KR")
        let today = try date(12, 25)
        func draft(lastMonth: Int, day: Int) throws -> SubscriptionDraft {
            let latest = try expense(" Gym ", 50_000, lastMonth, day)
            let monthly = MonthlyExpense(id: FrequentExpense.Key(latest), latest: latest)
            return SubscriptionDraft(monthly: monthly, today: today, calendar: calendar, locale: locale)
        }
        let paid = try draft(lastMonth: 12, day: 5)
        XCTAssertEqual(paid.name, "Gym")
        XCTAssertEqual(paid.amountText, "50000")
        XCTAssertEqual(paid.category, .health)
        let january = try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: 1, day: 5)))
        XCTAssertEqual(paid.startedAt, january)
        XCTAssertEqual(paid.nextRenewalAt, january)
        XCTAssertNoThrow(try paid.validated(calendar: calendar, locale: locale))
        XCTAssertEqual(try draft(lastMonth: 11, day: 5).startedAt, january)
        XCTAssertEqual(try draft(lastMonth: 11, day: 28).startedAt, try date(12, 28))
    }

    func testStoreSkipsNamesThatAreAlreadySubscriptions() throws {
        let container = try AppStore.openInMemory()
        let context = container.mainContext
        let store = ExpenseStore(context: context)
        for month in [10, 11, 12] {
            try store.add(expense("Gym", 50_000, month, 5), calendar: calendar)
        }
        let today = try date(12, 25)
        XCTAssertEqual(try store.monthlyExpenses(at: today, calendar: calendar).count, 1)
        context.insert(
            RecurringSubscription(
                name: "gym",
                money: Money(minorUnits: 50_000, currency: .krw),
                billingCycle: .monthly,
                startedAt: today,
                nextRenewalAt: today
            )
        )
        XCTAssertEqual(try store.monthlyExpenses(at: today, calendar: calendar), [])
    }

    private func suggest(_ expenses: [ValidExpense], excluding names: [String] = []) -> [MonthlyExpense] {
        MonthlyExpense.suggestions(
            from: expenses,
            excluding: names,
            today: (try? date(12, 25).addingTimeInterval(3_600)) ?? .distantPast,
            calendar: calendar
        )
    }

    private func expense(_ title: String, _ amount: Int, _ month: Int, _ day: Int) throws -> ValidExpense {
        ValidExpense(
            title: title,
            money: Money(minorUnits: amount, currency: .krw),
            spentAt: try date(month, day),
            category: .health,
            note: ""
        )
    }

    private func date(_ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: month, day: day)))
    }
}
