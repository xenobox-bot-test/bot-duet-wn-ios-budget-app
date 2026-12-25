import Foundation
import SwiftData

@MainActor
struct ExpenseStore {
    let context: ModelContext

    @discardableResult
    func add(_ values: ValidExpense, calendar: Calendar = .current) throws -> Expense {
        let expense = Expense(
            title: values.title,
            money: values.money,
            spentAt: values.spentAt,
            category: values.category,
            note: values.note,
            timeZone: calendar.timeZone
        )
        context.insert(expense)
        try context.saveOrRollback()
        return expense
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
}
