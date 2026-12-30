import Foundation

struct LimitSuggestion: Equatable, Identifiable, Sendable {
    let category: SpendingCategory
    let limit: Money

    var id: SpendingCategory { category }

    init(category: SpendingCategory, average: Money) {
        self.category = category
        let step = AmountStep.steps(in: average.currency)[0].minorUnits
        let steps = max(1, (average.minorUnits + step - 1) / step)
        limit = Money(minorUnits: steps * step, currency: average.currency)
    }
}
