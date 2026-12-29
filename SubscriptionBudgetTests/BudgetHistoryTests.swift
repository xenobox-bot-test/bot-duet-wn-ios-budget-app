import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class BudgetHistoryTests: XCTestCase {
    private var calendar: Calendar!
    private var container: ModelContainer!

    override func setUpWithError() throws {
        container = try AppStore.openInMemory()
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testEachPastMonthIsComparedWithItsOwnLimit() throws {
        let food = CategoryBudget(category: .food, limit: won(10_000))
        container.mainContext.insert(food)
        food.setLimit(won(20_000), at: try day(2026, 11, 1), calendar: calendar, rewritingHistory: false)
        let histories = try history(
            of: [
                expense(15_000, on: day(2026, 9, 3)),
                expense(15_000, on: day(2026, 11, 3)),
                expense(99_000, on: day(2026, 12, 3))
            ],
            budgets: [food]
        )
        XCTAssertEqual(histories.map(\.scope), [.category(.food)])
        let months = try XCTUnwrap(histories.first).months
        XCTAssertEqual(months.map(\.start), try [11, 10, 9].map { try day(2026, $0, 1) })
        XCTAssertEqual(months.map(\.status.limit), [won(20_000), won(10_000), won(10_000)])
        XCTAssertEqual(months.map(\.isKept), [true, true, false])
        XCTAssertEqual(histories.first?.keptCount, 2)
    }

    func testMonthsWithoutALimitAndMonthsBeforeTheFirstRecordAreLeftOut() throws {
        let total = CategoryBudget(scope: .total)
        container.mainContext.insert(total)
        total.setLimit(won(50_000), at: try day(2026, 11, 1), calendar: calendar, rewritingHistory: false)
        let histories = try history(of: [expense(60_000, on: day(2026, 9, 3))], budgets: [total])
        XCTAssertEqual(histories.map(\.scope), [.total])
        XCTAssertEqual(histories.first?.months.map(\.start), [try day(2026, 11, 1)])
        XCTAssertEqual(try history(of: [], budgets: [total]), [])
        XCTAssertEqual(
            try history(of: [expense(60_000, on: day(2026, 12, 3))], budgets: [total]), []
        )
    }

    private func history(of expenses: [Expense], budgets: [CategoryBudget]) throws -> [BudgetHistory] {
        try BudgetHistory.all(
            expenses: expenses,
            subscriptions: [],
            budgets: budgets,
            before: day(2026, 12, 29),
            calendar: calendar
        )
    }

    private func expense(_ amount: Int, on date: Date) -> Expense {
        Expense(title: "x", money: won(amount), spentAt: date, category: .food, timeZone: calendar.timeZone)
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
