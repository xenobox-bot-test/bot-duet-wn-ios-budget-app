import Foundation

struct BudgetHistory: Equatable, Identifiable {
    struct Month: Equatable, Identifiable {
        let start: Date
        let status: BudgetStatus

        var id: Date { start }
        var isKept: Bool { status.level != .exceeded }
    }

    static let longestSpan = 6

    let scope: BudgetScope
    let months: [Month]

    var id: BudgetScope { scope }
    var keptCount: Int { months.filter(\.isKept).count }

    static func all(
        expenses: [Expense],
        subscriptions: [RecurringSubscription],
        budgets: [CategoryBudget],
        before today: Date,
        calendar: Calendar
    ) throws -> [BudgetHistory] {
        let starts = RecentPeriods.starts(
            of: .month, endingAt: today, count: longestSpan + 1, calendar: calendar
        ).dropFirst()
        let summaries = try starts.map { start in
            (
                start: start,
                summary: try MonthlySummary(
                    expenses: expenses,
                    subscriptions: subscriptions,
                    budgets: budgets,
                    monthOf: start,
                    calendar: calendar
                )
            )
        }
        guard let oldest = summaries.lastIndex(where: { !$0.summary.totals.isEmpty }) else { return [] }
        let recorded = summaries.prefix(through: oldest)
        let scopes = [BudgetScope.total] + SpendingCategory.allCases.map { BudgetScope.category($0) }
        return scopes.compactMap { scope in
            let months = recorded.compactMap { month in
                month.summary.budget(for: scope).map { Month(start: month.start, status: $0) }
            }
            return months.isEmpty ? nil : BudgetHistory(scope: scope, months: months)
        }
    }
}
