import Foundation
import SwiftData

@MainActor
struct BudgetStore {
    let context: ModelContext

    func setLimit(
        _ limit: Money,
        for category: SpendingCategory,
        rewritingHistory: Bool = false,
        at date: Date = .now,
        calendar: Calendar = .current
    ) throws {
        let budget = try budget(for: category) ?? inserted(CategoryBudget(category: category))
        budget.setLimit(limit, at: date, calendar: calendar, rewritingHistory: rewritingHistory)
        try context.saveOrRollback()
    }

    func removeLimit(
        for category: SpendingCategory,
        rewritingHistory: Bool = false,
        at date: Date = .now,
        calendar: Calendar = .current
    ) throws {
        guard let budget = try budget(for: category) else { return }
        budget.setLimit(nil, at: date, calendar: calendar, rewritingHistory: rewritingHistory)
        if budget.pastLimits.isEmpty {
            context.delete(budget)
        }
        try context.saveOrRollback()
    }

    private func inserted(_ budget: CategoryBudget) -> CategoryBudget {
        context.insert(budget)
        return budget
    }

    private func budget(for category: SpendingCategory) throws -> CategoryBudget? {
        let code = category.rawValue
        let descriptor = FetchDescriptor<CategoryBudget>(
            predicate: #Predicate { $0.categoryCode == code }
        )
        return try context.fetch(descriptor).first
    }
}
