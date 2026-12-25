import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class FrequentExpenseTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testMostRepeatedComeFirstWithTheLatestAmount() throws {
        let expenses = try [
            expense("커피", 4_500, 12, 1),
            expense("커피 ", 4_800, 12, 20),
            expense("커피", 4_600, 12, 10),
            expense("Bus", 1_500, 12, 5, .transport),
            expense("bus", 1_600, 12, 22, .transport),
            expense("점심", 9_000, 12, 23),
            expense("점심", 9_500, 12, 24),
            expense("책", 20_000, 12, 24)
        ]
        let suggestions = suggest(expenses)
        XCTAssertEqual(suggestions.map(\.latest.title), ["커피 ", "점심", "bus"])
        XCTAssertEqual(suggestions.map(\.latest.money.minorUnits), [4_800, 9_500, 1_600])
        XCTAssertEqual(suggestions.map(\.count), [3, 2, 2])
    }

    func testSameTitleInOtherCategoriesIsNotMixed() throws {
        let expenses = try [
            expense("선물", 1_000, 12, 1, .food),
            expense("선물", 2_000, 12, 2, .other)
        ]
        XCTAssertEqual(suggest(expenses), [])
    }

    func testOldAndFutureExpensesDoNotCount() throws {
        XCTAssertEqual(suggest(try [expense("a", 1, 9, 26), expense("a", 1, 12, 1)]), [])
        XCTAssertEqual(suggest(try [expense("a", 1, 9, 27), expense("a", 1, 12, 1)]).count, 1)
        XCTAssertEqual(suggest(try [expense("a", 1, 12, 26), expense("a", 1, 12, 1)]), [])
    }

    func testOnlyThreeAreSuggested() throws {
        let expenses = try (0..<5).flatMap { index in
            try (1...2).map { try expense("지출 \(index)", 1_000, 12, $0 + index) }
        }
        XCTAssertEqual(suggest(expenses).map(\.latest.title), ["지출 4", "지출 3", "지출 2"])
    }

    func testFillingKeepsTheDayAndLeavesTheNoteEmpty() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        for day in [1, 20] {
            try store.add(
                ValidExpense(
                    title: "Coffee",
                    money: Money(minorUnits: 450, currency: .usd),
                    spentAt: date(12, day),
                    category: .food,
                    note: "친구와"
                ),
                calendar: calendar
            )
        }
        let frequent = try XCTUnwrap(
            try store.frequentExpenses(at: date(12, 25), calendar: calendar).first
        )
        let locale = Locale(identifier: "en_US")
        var draft = ExpenseDraft(today: try date(12, 25))
        XCTAssertTrue(draft.isUntouched)
        draft.fill(from: frequent, locale: locale)
        XCTAssertFalse(draft.isUntouched)
        XCTAssertEqual(
            try draft.validated(locale: locale),
            ValidExpense(
                title: "Coffee",
                money: Money(minorUnits: 450, currency: .usd),
                spentAt: try date(12, 25),
                category: .food,
                note: ""
            )
        )
    }

    private func suggest(_ expenses: [ValidExpense]) -> [FrequentExpense] {
        FrequentExpense.suggestions(
            from: expenses,
            today: (try? date(12, 25).addingTimeInterval(3_600)) ?? .distantPast,
            calendar: calendar
        )
    }

    private func expense(
        _ title: String,
        _ amount: Int,
        _ month: Int,
        _ day: Int,
        _ category: SpendingCategory = .food
    ) throws -> ValidExpense {
        ValidExpense(
            title: title,
            money: Money(minorUnits: amount, currency: .krw),
            spentAt: try date(month, day),
            category: category,
            note: ""
        )
    }

    private func date(_ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: month, day: day)))
    }
}
