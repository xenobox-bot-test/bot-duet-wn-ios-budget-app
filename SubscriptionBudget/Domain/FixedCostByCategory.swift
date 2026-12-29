import Foundation

struct FixedCostByCategory: Equatable, Sendable {
    let categories: [CategorySummary]

    init(charges: [(category: SpendingCategory, charge: RecurringCharge)]) throws {
        let totals = try SpendingCalculator.monthlyFixedTotalsByCurrency(of: charges.map { $0.charge })
        categories = try SpendingCategory.allCases.compactMap { category -> CategorySummary? in
            let matching = charges.filter { $0.category == category }.map { $0.charge }
            guard !matching.isEmpty else { return nil }
            let amounts = try SpendingCalculator.monthlyFixedTotalsByCurrency(of: matching)
            return CategorySummary(
                category: category,
                totals: amounts,
                shares: amounts.compactMap { SpendingShare(of: $0, in: totals) },
                budget: nil
            )
        }.largestFirst()
    }
}
