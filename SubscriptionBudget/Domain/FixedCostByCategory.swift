import Foundation

struct FixedCostByCategory: Equatable, Sendable {
    let categories: [CategorySummary]

    init(charges: [(category: SpendingCategory, charge: RecurringCharge)]) throws {
        let totals = try SpendingCalculator.monthlyFixedTotalsByCurrency(of: charges.map { $0.charge })
        let found = try SpendingCategory.allCases.compactMap { category -> CategorySummary? in
            let matching = charges.filter { $0.category == category }.map { $0.charge }
            guard !matching.isEmpty else { return nil }
            let amounts = try SpendingCalculator.monthlyFixedTotalsByCurrency(of: matching)
            return CategorySummary(
                category: category,
                totals: amounts,
                shares: amounts.compactMap { SpendingShare(of: $0, in: totals) },
                budget: nil
            )
        }
        categories = found.enumerated()
            .sorted { first, second in
                for currency in totals.map(\.currency) {
                    let left = first.element.amount(in: currency)
                    let right = second.element.amount(in: currency)
                    if left != right { return left > right }
                }
                return first.offset < second.offset
            }
            .map { $0.element }
    }
}

private extension CategorySummary {
    func amount(in currency: Currency) -> Int {
        totals.first { $0.currency == currency }?.minorUnits ?? 0
    }
}
