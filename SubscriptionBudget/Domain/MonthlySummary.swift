import Foundation

struct SpendingItem: Equatable, Sendable {
    let category: SpendingCategory
    let money: Money
}

struct BudgetLimit: Equatable, Sendable {
    let category: SpendingCategory
    let limit: Money
}

enum BudgetLevel: Equatable, Sendable {
    case within
    case near
    case exceeded
}

struct BudgetStatus: Equatable, Sendable {
    static let nearThreshold = Decimal(sign: .plus, exponent: -1, significand: 8)

    let limit: Money
    let spent: Money
    let untracked: [Money]

    var level: BudgetLevel {
        if spent.amount > limit.amount { return .exceeded }
        if spent.amount >= limit.amount * Self.nearThreshold { return .near }
        return .within
    }

    var fractionUsed: Double {
        guard limit.minorUnits > 0 else { return spent.minorUnits > 0 ? 1 : 0 }
        return Double(spent.minorUnits) / Double(limit.minorUnits)
    }

    var difference: Money {
        Money(minorUnits: abs(limit.minorUnits - spent.minorUnits), currency: limit.currency)
    }
}

struct CategorySummary: Equatable, Identifiable, Sendable {
    let category: SpendingCategory
    let totals: [Money]
    let budget: BudgetStatus?

    var id: SpendingCategory { category }
}

struct MonthlySummary: Equatable, Sendable {
    let expenseTotals: [Money]
    let subscriptionTotals: [Money]
    let totals: [Money]
    let categories: [CategorySummary]

    init(expenses: [SpendingItem], subscriptions: [SpendingItem], limits: [BudgetLimit]) throws {
        let items = expenses + subscriptions
        expenseTotals = try SpendingCalculator.totalsByCurrency(of: expenses.map(\.money))
        subscriptionTotals = try SpendingCalculator.totalsByCurrency(of: subscriptions.map(\.money))
        totals = try SpendingCalculator.totalsByCurrency(of: items.map(\.money))
        categories = try SpendingCategory.allCases.compactMap { category in
            let amounts = items.filter { $0.category == category }.map(\.money)
            let categoryTotals = try SpendingCalculator.totalsByCurrency(of: amounts)
            let limit = limits.first { $0.category == category }?.limit
            guard limit != nil || !categoryTotals.isEmpty else { return nil }
            return CategorySummary(
                category: category,
                totals: categoryTotals,
                budget: limit.map { limit in
                    BudgetStatus(
                        limit: limit,
                        spent: categoryTotals.first { $0.currency == limit.currency }
                            ?? .zero(limit.currency),
                        untracked: categoryTotals.filter { $0.currency != limit.currency }
                    )
                }
            )
        }
    }

    var exceededCategories: [SpendingCategory] {
        categories.filter { $0.budget?.level == .exceeded }.map(\.category)
    }
}
