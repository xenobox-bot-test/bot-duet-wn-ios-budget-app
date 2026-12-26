import Foundation

struct SpendingItem: Equatable, Sendable {
    let category: SpendingCategory
    let money: Money
}

struct BudgetLimit: Equatable, Sendable {
    let scope: BudgetScope
    let limit: Money

    init(scope: BudgetScope, limit: Money) {
        self.scope = scope
        self.limit = limit
    }

    init(category: SpendingCategory, limit: Money) {
        self.init(scope: .category(category), limit: limit)
    }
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

    init(limit: Money, spent: Money, untracked: [Money]) {
        self.limit = limit
        self.spent = spent
        self.untracked = untracked
    }

    init(limit: Money, totals: [Money]) {
        self.init(
            limit: limit,
            spent: totals.first { $0.currency == limit.currency } ?? .zero(limit.currency),
            untracked: totals.filter { $0.currency != limit.currency }
        )
    }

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

struct SpendingShare: Equatable, Sendable {
    let currency: Currency?
    let percent: Int

    init?(of part: Money, in totals: [Money]) {
        guard
            let total = totals.first(where: { $0.currency == part.currency }),
            total.minorUnits > 0, part.minorUnits > 0
        else { return nil }
        let rounded = Int((Double(part.minorUnits) / Double(total.minorUnits) * 100).rounded())
        currency = totals.count > 1 ? part.currency : nil
        percent = part.minorUnits < total.minorUnits ? min(rounded, 99) : 100
    }
}

struct CategorySummary: Equatable, Identifiable, Sendable {
    let category: SpendingCategory
    let totals: [Money]
    let shares: [SpendingShare]
    let budget: BudgetStatus?

    var id: SpendingCategory { category }
}

struct MonthlySummary: Equatable, Sendable {
    let expenseTotals: [Money]
    let subscriptionTotals: [Money]
    let totals: [Money]
    let totalBudget: BudgetStatus?
    let categories: [CategorySummary]

    init(expenses: [SpendingItem], subscriptions: [SpendingItem], limits: [BudgetLimit]) throws {
        let items = expenses + subscriptions
        expenseTotals = try SpendingCalculator.totalsByCurrency(of: expenses.map(\.money))
        subscriptionTotals = try SpendingCalculator.totalsByCurrency(of: subscriptions.map(\.money))
        let totals = try SpendingCalculator.totalsByCurrency(of: items.map(\.money))
        self.totals = totals
        totalBudget = limits.first { $0.scope == .total }.map {
            BudgetStatus(limit: $0.limit, totals: totals)
        }
        categories = try SpendingCategory.allCases.compactMap { category in
            let amounts = items.filter { $0.category == category }.map(\.money)
            let categoryTotals = try SpendingCalculator.totalsByCurrency(of: amounts)
            let limit = limits.first { $0.scope == .category(category) }?.limit
            guard limit != nil || !categoryTotals.isEmpty else { return nil }
            return CategorySummary(
                category: category,
                totals: categoryTotals,
                shares: categoryTotals.compactMap { SpendingShare(of: $0, in: totals) },
                budget: limit.map { BudgetStatus(limit: $0, totals: categoryTotals) }
            )
        }
    }

    func categories(at level: BudgetLevel) -> [CategorySummary] {
        categories.filter { $0.budget?.level == level }
    }

    func totals(for scope: BudgetScope) -> [Money] {
        switch scope {
        case .total: totals
        case .category(let category): categories.first { $0.category == category }?.totals ?? []
        }
    }

    func budget(for scope: BudgetScope) -> BudgetStatus? {
        switch scope {
        case .total: totalBudget
        case .category(let category): categories.first { $0.category == category }?.budget
        }
    }

    func budgets(at level: BudgetLevel) -> [(scope: BudgetScope, status: BudgetStatus)] {
        let statuses = [(scope: BudgetScope.total, status: totalBudget)]
            + categories.map { (scope: BudgetScope.category($0.category), status: $0.budget) }
        return statuses.compactMap { scope, status in
            guard let status, status.level == level else { return nil }
            return (scope: scope, status: status)
        }
    }
}
