import Foundation
import SwiftData

@MainActor
struct BudgetStore {
    let context: ModelContext

    func setLimit(
        _ limit: Money,
        for scope: BudgetScope,
        rewritingHistory: Bool = false,
        at date: Date = .now,
        calendar: Calendar = .current
    ) throws {
        let budget = try budget(for: scope) ?? inserted(CategoryBudget(scope: scope))
        budget.setLimit(limit, at: date, calendar: calendar, rewritingHistory: rewritingHistory)
        try context.saveOrRollback()
    }

    func removeLimit(
        for scope: BudgetScope,
        rewritingHistory: Bool = false,
        at date: Date = .now,
        calendar: Calendar = .current
    ) throws {
        guard let budget = try budget(for: scope) else { return }
        budget.setLimit(nil, at: date, calendar: calendar, rewritingHistory: rewritingHistory)
        if budget.pastLimits.isEmpty {
            context.delete(budget)
        }
        try context.saveOrRollback()
    }

    func forecast(
        saving money: Money,
        for scope: BudgetScope,
        on date: Date,
        replacing replaced: Expense? = nil,
        calendar: Calendar = .current
    ) throws -> BudgetStatus? {
        guard
            let budget = try budget(for: scope),
            let limit = try budget.limit(inMonthOf: date, calendar: calendar),
            limit.limit.currency == money.currency,
            let month = calendar.dateInterval(of: .month, for: date)
        else { return nil }
        let widestZoneGap: TimeInterval = 26 * 60 * 60
        let start = month.start.addingTimeInterval(-widestZoneGap)
        let end = month.end.addingTimeInterval(widestZoneGap)
        let expenses = try context.fetch(
            FetchDescriptor<Expense>(
                predicate: #Predicate { $0.spentAt >= start && $0.spentAt < end }
            )
        )
        let recorded = try MonthlySummary(
            expenses: expenses.filter { $0.id != replaced?.id && scope.includes($0.category) },
            subscriptions: context.fetch(FetchDescriptor<RecurringSubscription>()),
            budgets: [budget],
            monthOf: date,
            calendar: calendar
        )
        let spent = recorded.budget(for: scope)?.spent
        return BudgetStatus(
            limit: limit.limit,
            spent: try (spent ?? .zero(money.currency)).adding(money),
            untracked: []
        )
    }

    func averageSpending(
        for scope: BudgetScope,
        before date: Date = .now,
        calendar: Calendar = .current
    ) throws -> [AverageSpending] {
        guard let thisMonth = calendar.dateInterval(of: .month, for: date)?.start else { return [] }
        let months = (1...AverageSpending.longestSpan).compactMap {
            calendar.date(byAdding: .month, value: -$0, to: thisMonth)
        }
        let start = (months.last ?? thisMonth).addingTimeInterval(-26 * 60 * 60)
        let expenses = try context.fetch(
            FetchDescriptor<Expense>(predicate: #Predicate { $0.spentAt >= start })
        )
        let subscriptions = try context.fetch(FetchDescriptor<RecurringSubscription>())
        let totals = try months.map { month in
            try MonthlySummary(
                expenses: expenses,
                subscriptions: subscriptions,
                budgets: [],
                monthOf: month,
                calendar: calendar
            ).totals(for: scope)
        }
        return try Currency.allCases.compactMap { currency in
            try AverageSpending(
                newestMonthFirst: totals.map { month in
                    month.first { $0.currency == currency } ?? .zero(currency)
                },
                currency: currency
            )
        }
    }

    func limitSuggestions(
        before date: Date = .now,
        calendar: Calendar = .current
    ) throws -> [LimitSuggestion] {
        try SpendingCategory.allCases.compactMap { category in
            guard try budget(for: .category(category))?.limit() == nil else { return nil }
            let averages = try averageSpending(for: .category(category), before: date, calendar: calendar)
            return averages.first.map { LimitSuggestion(category: category, average: $0.money) }
        }
    }

    func setLimits(
        _ suggestions: [LimitSuggestion],
        at date: Date = .now,
        calendar: Calendar = .current
    ) throws {
        for suggestion in suggestions {
            let scope = BudgetScope.category(suggestion.category)
            let budget = try budget(for: scope) ?? inserted(CategoryBudget(scope: scope))
            budget.setLimit(suggestion.limit, at: date, calendar: calendar, rewritingHistory: false)
        }
        try context.saveOrRollback()
    }

    private func inserted(_ budget: CategoryBudget) -> CategoryBudget {
        context.insert(budget)
        return budget
    }

    private func budget(for scope: BudgetScope) throws -> CategoryBudget? {
        let code = scope.code
        let descriptor = FetchDescriptor<CategoryBudget>(
            predicate: #Predicate { $0.categoryCode == code }
        )
        return try context.fetch(descriptor).first
    }
}

extension BudgetStore {
    func setLimit(
        _ limit: Money,
        for category: SpendingCategory,
        rewritingHistory: Bool = false,
        at date: Date = .now,
        calendar: Calendar = .current
    ) throws {
        try setLimit(
            limit,
            for: .category(category),
            rewritingHistory: rewritingHistory,
            at: date,
            calendar: calendar
        )
    }

    func removeLimit(
        for category: SpendingCategory,
        rewritingHistory: Bool = false,
        at date: Date = .now,
        calendar: Calendar = .current
    ) throws {
        try removeLimit(
            for: .category(category), rewritingHistory: rewritingHistory, at: date, calendar: calendar
        )
    }

    func forecast(
        saving money: Money,
        for category: SpendingCategory,
        on date: Date,
        replacing replaced: Expense? = nil,
        calendar: Calendar = .current
    ) throws -> BudgetStatus? {
        try forecast(
            saving: money, for: .category(category), on: date, replacing: replaced, calendar: calendar
        )
    }

    func averageSpending(
        for category: SpendingCategory,
        before date: Date = .now,
        calendar: Calendar = .current
    ) throws -> [AverageSpending] {
        try averageSpending(for: .category(category), before: date, calendar: calendar)
    }
}
