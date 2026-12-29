import Foundation

struct PossibleSavings: Equatable, Sendable {
    let monthly: [Money]
    let yearly: [Money]

    init?(charges: [RecurringCharge]) throws {
        guard !charges.isEmpty else { return nil }
        monthly = try SpendingCalculator.monthlyFixedTotalsByCurrency(of: charges)
        yearly = try SpendingCalculator.yearlyFixedTotalsByCurrency(of: charges)
    }
}
