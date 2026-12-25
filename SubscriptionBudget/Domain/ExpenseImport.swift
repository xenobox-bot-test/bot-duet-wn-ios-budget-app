import Foundation

typealias ExpenseImport = ImportFile<ValidExpense>
typealias ExpenseImportPlan = ImportPlan<ValidExpense>

extension ImportFile where Values == ValidExpense {
    init(_ document: CSVDocument, calendar: Calendar) throws {
        try self.init(
            document,
            required: CSVExporter.expenseColumns,
            optional: ["id"],
            calendar: calendar
        ) { row in
            ValidExpense(
                title: try row.title("title"),
                money: try row.money(),
                spentAt: try row.day("date"),
                category: try row.category(),
                note: row.text("note")
            )
        }
    }

    func plan(besides recorded: [RecordedEntry<ValidExpense>], calendar: Calendar) -> ExpenseImportPlan {
        ImportPlan(rows, besides: recorded) { ExpenseIdentity($0, calendar: calendar) }
    }
}

private struct ExpenseIdentity: Hashable {
    let day: Date
    let title: String
    let money: Money
    let category: SpendingCategory
    let note: String

    init(_ values: ValidExpense, calendar: Calendar) {
        day = calendar.startOfDay(for: values.spentAt)
        title = values.title.trimmingCharacters(in: .whitespacesAndNewlines)
        money = values.money
        category = values.category
        note = values.note.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
