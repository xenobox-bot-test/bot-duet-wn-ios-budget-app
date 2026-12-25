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
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let expense = try store.add(validDraft().validated(locale: locale))

        var draft = try ExpenseDraft(expense: expense, calendar: .current, locale: locale)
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
        XCTAssertEqual(
            try ExpenseDraft(expense: XCTUnwrap(all.first), calendar: .current, locale: locale),
            draft
        )
    }

    func testDeleteRemovesOnlySelectedExpense() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let removed = try store.add(validDraft().validated(locale: locale))
        let kept = try store.add(validDraft().validated(locale: locale))
        let keptIdentifier = kept.id

        try store.delete([removed])

        XCTAssertEqual(try fetch(container).map(\.id), [keptIdentifier])
    }

    func testDeletedExpenseComesBackUnchanged() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        var draft = validDraft()
        draft.note = "gift"
        draft.category = .health
        let expense = try store.add(draft.validated(locale: locale))
        expense.timeZoneIdentifier = "America/Los_Angeles"
        expense.currencyCode = "XXX"
        try container.mainContext.save()
        let before = DeletedExpense(expense)

        let deleted = try store.delete([expense])
        XCTAssertEqual(deleted, [before])
        XCTAssertTrue(try fetch(container).isEmpty)

        try store.restore(deleted)
        XCTAssertEqual(try fetch(container).map(DeletedExpense.init), [before])
    }

    func testRestoringKeepsARecordThatIsAlreadyBack() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let deleted = try store.delete([store.add(validDraft().validated(locale: locale))])
        try store.restore(deleted)
        let restored = try XCTUnwrap(
            container.mainContext.fetch(FetchDescriptor<Expense>()).first
        )
        restored.title = "Edited"
        try container.mainContext.save()

        try store.restore(deleted)
        XCTAssertEqual(try fetch(container).map(\.title), ["Edited"])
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

    func testMonthSectionsReadEachDateOnce() throws {
        let calendar = Calendar(identifier: .gregorian)
        let days = (0..<200).map { today.addingTimeInterval(Double(($0 * 37) % 200) * 86_400) }
        var reads = 0
        let sections = MonthSection.group(
            days,
            by: {
                reads += 1
                return $0
            },
            calendar: calendar
        )
        XCTAssertEqual(reads, days.count)
        XCTAssertEqual(sections.flatMap(\.elements), days.sorted(by: >))
        for section in sections {
            XCTAssertTrue(
                section.elements.allSatisfy {
                    calendar.isDate($0, equalTo: section.month, toGranularity: .month)
                }
            )
        }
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
}
