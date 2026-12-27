import Foundation

struct BudgetPlan: Equatable, Sendable {
    enum Balance: Equatable, Sendable {
        case unassigned(Money)
        case exceeded(Money)
    }

    let categoryTotals: [Money]
    let balance: Balance?

    init?(total: Money?, categories: [Money]) {
        guard
            !categories.isEmpty,
            let totals = try? SpendingCalculator.totalsByCurrency(of: categories)
        else { return nil }
        categoryTotals = totals
        guard let total, totals.count == 1, let sum = totals.first, sum.currency == total.currency else {
            balance = nil
            return
        }
        let left = total.minorUnits - sum.minorUnits
        let difference = Money(minorUnits: abs(left), currency: total.currency)
        balance = left < 0 ? .exceeded(difference) : .unassigned(difference)
    }
}
