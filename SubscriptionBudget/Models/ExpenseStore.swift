import Foundation
import SwiftData

@MainActor
struct ExpenseStore {
    let context: ModelContext

    @discardableResult
    func add(_ values: ValidExpense, calendar: Calendar = .current) throws -> Expense {
        let expense = inserted(values, calendar: calendar)
        try context.saveOrRollback()
        return expense
    }

    func add(_ values: [ValidExpense], calendar: Calendar = .current) throws {
        for value in values {
            _ = inserted(value, calendar: calendar)
        }
        try context.saveOrRollback()
    }

    func usualCategory(for title: String) throws -> SpendingCategory? {
        try latest(titled: title)?.category
    }

    func lastExpense(titled title: String, calendar: Calendar = .current) throws -> ValidExpense? {
        try latest(titled: title.trimmingCharacters(in: .whitespacesAndNewlines))?.values(in: calendar)
    }

    private func latest(titled title: String) throws -> Expense? {
        var latest = FetchDescriptor<Expense>(
            predicate: #Predicate { $0.title == title },
            sortBy: [SortDescriptor(\.spentAt, order: .reverse)]
        )
        latest.fetchLimit = 1
        return try context.fetch(latest).first
    }

    func titles(like text: String, limit: Int = 3) throws -> [String] {
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { return [] }
        var matching = FetchDescriptor<Expense>(
            predicate: #Predicate { $0.title.localizedStandardContains(typed) },
            sortBy: [SortDescriptor(\.spentAt, order: .reverse)]
        )
        matching.fetchLimit = 200
        var seen: Set<String> = []
        let titles = try context.fetch(matching).map { InstalmentTitle($0.title).name }.filter {
            seen.insert(FrequentExpense.Key.comparable($0)).inserted
        }
        return titles.contains(typed) ? [] : Array(titles.prefix(limit))
    }

    func isRecorded(_ values: ValidExpense, calendar: Calendar = .current) throws -> Bool {
        let amount = values.money.minorUnits
        let currency = values.money.currency.rawValue
        let title = FrequentExpense.Key.comparable(values.title)
        return try context.fetch(
            FetchDescriptor<Expense>(
                predicate: #Predicate { $0.amountMinorUnits == amount && $0.currencyCode == currency }
            )
        ).contains {
            FrequentExpense.Key.comparable($0.title) == title
                && calendar.isDate($0.spentDate(in: calendar), inSameDayAs: values.spentAt)
        }
    }

    func plan(for file: ExpenseImport, calendar: Calendar = .current) throws -> ExpenseImportPlan {
        let recorded = try context.fetch(FetchDescriptor<Expense>()).map {
            RecordedEntry(id: $0.id, values: try? $0.values(in: calendar))
        }
        return file.plan(besides: recorded, calendar: calendar)
    }

    @discardableResult
    func addNewRows(in file: ExpenseImport, calendar: Calendar = .current) throws -> Int {
        let rows = try plan(for: file, calendar: calendar).newRows
        for row in rows {
            _ = inserted(row.values, id: row.recordID ?? UUID(), calendar: calendar)
        }
        try context.saveOrRollback()
        return rows.count
    }

    func frequentExpenses(at today: Date = .now, calendar: Calendar = .current) throws -> [FrequentExpense] {
        let margin = Double(FrequentExpense.dayCount + 2) * 24 * 60 * 60
        let start = today.addingTimeInterval(-margin)
        let recent = try context.fetch(
            FetchDescriptor<Expense>(predicate: #Predicate { $0.spentAt >= start })
        )
        return FrequentExpense.suggestions(
            from: recent.compactMap { try? $0.values(in: calendar) },
            today: today,
            calendar: calendar
        )
    }

    func monthlyExpenses(at today: Date = .now, calendar: Calendar = .current) throws -> [MonthlyExpense] {
        let margin = Double((MonthlyExpense.monthCount + 1) * 31 + 2) * 24 * 60 * 60
        let start = today.addingTimeInterval(-margin)
        let recent = try context.fetch(
            FetchDescriptor<Expense>(predicate: #Predicate { $0.spentAt >= start })
        )
        return MonthlyExpense.suggestions(
            from: recent.compactMap { try? $0.values(in: calendar) },
            excluding: try context.fetch(FetchDescriptor<RecurringSubscription>()).map(\.name),
            today: today,
            calendar: calendar
        )
    }

    func update(
        _ expense: Expense,
        with values: ValidExpense,
        calendar: Calendar = .current
    ) throws {
        expense.title = values.title
        expense.amountMinorUnits = values.money.minorUnits
        expense.currencyCode = values.money.currency.rawValue
        expense.spentAt = values.spentAt
        expense.timeZoneIdentifier = calendar.timeZone.identifier
        expense.categoryCode = values.category.rawValue
        expense.note = values.note
        expense.receipt = values.receipt
        try context.saveOrRollback()
    }

    @discardableResult
    func move(_ expenses: [Expense], to category: SpendingCategory) throws -> MovedExpenses {
        let changed = expenses.filter { $0.categoryCode != category.rawValue }
        let moved = MovedExpenses(
            category: category,
            previousCodes: Dictionary(changed.map { ($0.id, $0.categoryCode) }) { first, _ in first }
        )
        for expense in changed {
            expense.categoryCode = category.rawValue
        }
        try context.saveOrRollback()
        return moved
    }

    @discardableResult
    func attach(_ tag: String, to expenses: [Expense]) throws -> TaggedExpenses {
        let changed = expenses.filter { !NoteTags.contains(tag, in: $0.note) }
        let tagged = TaggedExpenses(
            tag: tag,
            previousNotes: Dictionary(changed.map { ($0.id, $0.note) }) { first, _ in first }
        )
        for expense in changed {
            expense.note = expense.note.isEmpty ? tag : "\(expense.note) \(tag)"
        }
        try context.saveOrRollback()
        return tagged
    }

    func detach(_ tagged: TaggedExpenses) throws {
        let ids = Array(tagged.previousNotes.keys)
        let expenses = try context.fetch(
            FetchDescriptor<Expense>(predicate: #Predicate { ids.contains($0.id) })
        )
        for expense in expenses {
            expense.note = tagged.previousNotes[expense.id] ?? expense.note
        }
        try context.saveOrRollback()
    }

    func moveBack(_ moved: MovedExpenses) throws {
        let ids = Array(moved.previousCodes.keys)
        let expenses = try context.fetch(
            FetchDescriptor<Expense>(predicate: #Predicate { ids.contains($0.id) })
        )
        for expense in expenses {
            expense.categoryCode = moved.previousCodes[expense.id] ?? expense.categoryCode
        }
        try context.saveOrRollback()
    }

    @discardableResult
    func delete(_ expenses: [Expense]) throws -> [DeletedExpense] {
        let deleted = expenses.map(DeletedExpense.init)
        for expense in expenses {
            context.delete(expense)
        }
        try context.saveOrRollback()
        return deleted
    }

    func restore(_ deleted: [DeletedExpense]) throws {
        let ids = deleted.map(\.id)
        let recorded = try context.fetch(
            FetchDescriptor<Expense>(predicate: #Predicate { ids.contains($0.id) })
        ).map(\.id)
        for expense in deleted where !recorded.contains(expense.id) {
            context.insert(expense.expense())
        }
        try context.saveOrRollback()
    }

    func rename(_ expenses: [Expense], to title: String) throws {
        let typed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { throw ExpenseDraftError.emptyTitle }
        for expense in expenses {
            expense.title = typed + InstalmentTitle(expense.title).part
        }
        try context.saveOrRollback()
    }

    private func inserted(
        _ values: ValidExpense,
        id: UUID = UUID(),
        calendar: Calendar
    ) -> Expense {
        let expense = Expense(
            id: id,
            title: values.title,
            money: values.money,
            spentAt: values.spentAt,
            category: values.category,
            note: values.note,
            timeZone: calendar.timeZone
        )
        expense.receipt = values.receipt
        context.insert(expense)
        return expense
    }
}
