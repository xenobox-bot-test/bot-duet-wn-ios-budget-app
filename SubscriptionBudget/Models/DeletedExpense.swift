import Foundation

struct DeletedExpense: Codable, Equatable, Sendable {
    let id: UUID
    let title: String
    let amountMinorUnits: Int
    let currencyCode: String
    let spentAt: Date
    let categoryCode: String
    let note: String
    let timeZoneIdentifier: String?
    let receipt: Data?

    init(_ expense: Expense) {
        id = expense.id
        title = expense.title
        amountMinorUnits = expense.amountMinorUnits
        currencyCode = expense.currencyCode
        spentAt = expense.spentAt
        categoryCode = expense.categoryCode
        note = expense.note
        timeZoneIdentifier = expense.timeZoneIdentifier
        receipt = expense.receipt
    }

    func expense() -> Expense {
        let expense = Expense(
            id: id,
            title: title,
            money: Money(minorUnits: amountMinorUnits, currency: .krw),
            spentAt: spentAt,
            note: note
        )
        expense.currencyCode = currencyCode
        expense.categoryCode = categoryCode
        expense.timeZoneIdentifier = timeZoneIdentifier
        expense.receipt = receipt
        return expense
    }
}
