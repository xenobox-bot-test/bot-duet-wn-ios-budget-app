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

    func newRows(
        in file: ExpenseImport,
        calendar: Calendar = .current
    ) throws -> [ExpenseImport.Row] {
        let recorded = try context.fetch(FetchDescriptor<Expense>())
            .compactMap { try? $0.values(in: calendar) }
        return file.newRows(besides: recorded, calendar: calendar)
    }

    @discardableResult
    func addNewRows(in file: ExpenseImport, calendar: Calendar = .current) throws -> Int {
        let rows = try newRows(in: file, calendar: calendar)
        for row in rows {
            _ = inserted(row.values, calendar: calendar)
        }
        try context.saveOrRollback()
        return rows.count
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
        try context.saveOrRollback()
    }

    func delete(_ expenses: [Expense]) throws {
        for expense in expenses {
            context.delete(expense)
        }
        try context.saveOrRollback()
    }

    private func inserted(_ values: ValidExpense, calendar: Calendar) -> Expense {
        let expense = Expense(
            title: values.title,
            money: values.money,
            spentAt: values.spentAt,
            category: values.category,
            note: values.note,
            timeZone: calendar.timeZone
        )
        context.insert(expense)
        return expense
    }
}
