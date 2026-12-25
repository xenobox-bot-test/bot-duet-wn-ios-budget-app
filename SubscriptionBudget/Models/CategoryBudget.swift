import Foundation
import SwiftData

@Model
final class CategoryBudget {
    @Attribute(.unique) var categoryCode: String = "other"
    var limitMinorUnits: Int = 0
    var currencyCode: String = "KRW"

    init(category: SpendingCategory, limit: Money) {
        categoryCode = category.rawValue
        limitMinorUnits = limit.minorUnits
        currencyCode = limit.currency.rawValue
    }

    func limit() throws -> BudgetLimit {
        guard let currency = Currency(rawValue: currencyCode) else {
            throw ModelValueError.unsupportedCurrency(currencyCode)
        }
        guard let category = SpendingCategory(rawValue: categoryCode) else {
            throw ModelValueError.unsupportedCategory(categoryCode)
        }
        return BudgetLimit(
            category: category,
            limit: Money(minorUnits: limitMinorUnits, currency: currency)
        )
    }
}
