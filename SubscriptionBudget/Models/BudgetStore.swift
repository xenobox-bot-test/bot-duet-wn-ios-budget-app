import Foundation
import SwiftData

@MainActor
struct BudgetStore {
    let context: ModelContext

    func setLimit(_ limit: Money, for category: SpendingCategory) throws {
        if let budget = try budget(for: category) {
            budget.limitMinorUnits = limit.minorUnits
            budget.currencyCode = limit.currency.rawValue
        } else {
            context.insert(CategoryBudget(category: category, limit: limit))
        }
        try context.saveOrRollback()
    }

    func removeLimit(for category: SpendingCategory) throws {
        guard let budget = try budget(for: category) else { return }
        context.delete(budget)
        try context.saveOrRollback()
    }

    private func budget(for category: SpendingCategory) throws -> CategoryBudget? {
        let code = category.rawValue
        let descriptor = FetchDescriptor<CategoryBudget>(
            predicate: #Predicate { $0.categoryCode == code }
        )
        return try context.fetch(descriptor).first
    }
}
