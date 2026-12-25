import Foundation
import SwiftData

@Model
final class Expense {
    @Attribute(.unique) var id: UUID = UUID()
    var title: String = ""
    var amountMinorUnits: Int = 0
    var currencyCode: String = "KRW"
    var spentAt: Date = Date.distantPast
    var categoryCode: String = "other"
    var note: String = ""

    init(
        id: UUID = UUID(),
        title: String,
        money: Money,
        spentAt: Date,
        category: SpendingCategory = .other,
        note: String = ""
    ) {
        self.id = id
        self.title = title
        self.amountMinorUnits = money.minorUnits
        self.currencyCode = money.currency.rawValue
        self.spentAt = spentAt
        self.categoryCode = category.rawValue
        self.note = note
    }

    var category: SpendingCategory {
        SpendingCategory(rawValue: categoryCode) ?? .other
    }

    func money() throws -> Money {
        guard let currency = Currency(rawValue: currencyCode) else {
            throw ModelValueError.unsupportedCurrency(currencyCode)
        }
        return Money(minorUnits: amountMinorUnits, currency: currency)
    }

    func spentDate(in calendar: Calendar) -> Date {
        spentAt
    }

    func datedAmount(in calendar: Calendar) throws -> DatedAmount {
        try DatedAmount(money: money(), date: spentDate(in: calendar))
    }

    func exportRow(calendar: Calendar) throws -> ExpenseExportRow {
        try ExpenseExportRow(
            date: spentDate(in: calendar),
            title: title,
            category: category,
            money: money(),
            note: note
        )
    }
}
