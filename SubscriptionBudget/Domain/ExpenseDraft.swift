import Foundation

enum ExpenseDraftError: Error, Equatable {
    case emptyTitle
    case invalidAmount
}

struct ValidExpense: Equatable, Sendable {
    let title: String
    let money: Money
    let spentAt: Date
    let category: SpendingCategory
    let note: String
}

struct ExpenseDraft: Equatable {
    var title = ""
    var amountText = ""
    var currency = Currency.krw
    var spentAt: Date
    var category = SpendingCategory.other
    var note = ""

    init(today: Date) {
        spentAt = today
    }

    init(expense: Expense, calendar: Calendar, locale: Locale = .current) throws {
        let money = try expense.money()
        title = expense.title
        amountText = AmountParser.editableText(for: money, locale: locale)
        currency = money.currency
        spentAt = expense.spentDate(in: calendar)
        category = expense.category
        note = expense.note
    }

    func validated(locale: Locale = .current) throws -> ValidExpense {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { throw ExpenseDraftError.emptyTitle }
        guard
            let money = AmountParser.parse(amountText, currency: currency, locale: locale),
            money.minorUnits > 0
        else { throw ExpenseDraftError.invalidAmount }
        return ValidExpense(
            title: trimmedTitle,
            money: money,
            spentAt: spentAt,
            category: category,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}
