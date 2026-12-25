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

    func forecast(
        saving money: Money,
        for category: SpendingCategory,
        on date: Date,
        replacing replaced: Expense? = nil,
        calendar: Calendar = .current
    ) throws -> BudgetStatus? {
        guard
            let budget = try budget(for: category),
            let limit = try budget.limit(inMonthOf: date, calendar: calendar),
            limit.limit.currency == money.currency,
            let month = calendar.dateInterval(of: .month, for: date)
        else { return nil }
        let widestZoneGap: TimeInterval = 26 * 60 * 60
        let start = month.start.addingTimeInterval(-widestZoneGap)
        let end = month.end.addingTimeInterval(widestZoneGap)
        let code = category.rawValue
        let expenses = try context.fetch(
            FetchDescriptor<Expense>(
                predicate: #Predicate {
                    $0.categoryCode == code && $0.spentAt >= start && $0.spentAt < end
                }
            )
        )
        let recorded = try MonthlySummary(
            expenses: expenses.filter { $0.id != replaced?.id },
            subscriptions: context.fetch(FetchDescriptor<RecurringSubscription>()),
            budgets: [budget],
            monthOf: date,
            calendar: calendar
        )
        let spent = recorded.categories.first { $0.category == category }?.budget?.spent
        return BudgetStatus(
            limit: limit.limit,
            spent: try (spent ?? .zero(money.currency)).adding(money),
            untracked: []
        )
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
