import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class ExpenseCRUDTests: XCTestCase {
    private let locale = Locale(identifier: "ko_KR")
    private let today = Date(timeIntervalSince1970: 1_798_182_000)
    private var verificationContext: ModelContext?

    func testDraftRejectsInvalidInput() {
        var untitled = validDraft()
        untitled.title = "\n"
        XCTAssertThrowsError(try untitled.validated(locale: locale)) { error in
            XCTAssertEqual(error as? ExpenseDraftError, .emptyTitle)
        }
        var free = validDraft()
        free.amountText = "0"
        XCTAssertThrowsError(try free.validated(locale: locale)) { error in
            XCTAssertEqual(error as? ExpenseDraftError, .invalidAmount)
        }
    }

    func testAddAndEditPersistEveryField() throws {
        let container = try makeContainer()
        let store = ExpenseStore(context: container.mainContext)
        let expense = try store.add(validDraft().validated(locale: locale))

        var draft = try ExpenseDraft(expense: expense, locale: locale)
        XCTAssertEqual(draft.title, "점심")
        draft.title = "Book"
        draft.currency = .usd
        draft.amountText = "15.25"
        draft.spentAt = today.addingTimeInterval(-86_400)
        draft.category = .productivity
        draft.note = "gift"
        try store.update(expense, with: draft.validated(locale: locale))

        let all = try fetch(container)
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(try ExpenseDraft(expense: XCTUnwrap(all.first), locale: locale), draft)
    }

    func testDeleteRemovesOnlySelectedExpense() throws {
        let container = try makeContainer()
        let store = ExpenseStore(context: container.mainContext)
        let removed = try store.add(validDraft().validated(locale: locale))
        let kept = try store.add(validDraft().validated(locale: locale))
        let keptIdentifier = kept.id

        try store.delete([removed])

        XCTAssertEqual(try fetch(container).map(\.id), [keptIdentifier])
    }

    func testMonthSectionsAreNewestFirst() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        let days = try [(2026, 11, 30), (2026, 12, 1), (2026, 12, 25), (2025, 12, 31)].map {
            try XCTUnwrap(
                calendar.date(from: DateComponents(year: $0.0, month: $0.1, day: $0.2))
            )
        }
        let sections = MonthSection.group(days, by: { $0 }, calendar: calendar)
        XCTAssertEqual(sections.map(\.elements), [[days[2], days[1]], [days[0]], [days[3]]])
        XCTAssertEqual(sections.first?.month, days[1])
    }

    private func validDraft() -> ExpenseDraft {
        var draft = ExpenseDraft(today: today)
        draft.title = " 점심 "
        draft.amountText = "9,500"
        draft.category = .food
        return draft
    }

    private func fetch(_ container: ModelContainer) throws -> [Expense] {
        let context = ModelContext(container)
        verificationContext = context
        return try context.fetch(FetchDescriptor<Expense>())
    }

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Expense.self, RecurringSubscription.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }
}
