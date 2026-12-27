import Foundation

struct FoundSpending: Equatable, Sendable {
    let average: Money
    let latest: DayDistance?

    init?(expenses: [DatedAmount], today: Date, calendar: Calendar) {
        guard
            expenses.count > 1,
            let totals = try? SpendingCalculator.totalsByCurrency(of: expenses.map(\.money)),
            totals.count == 1
        else { return nil }
        average = Money(minorUnits: totals[0].minorUnits / expenses.count, currency: totals[0].currency)
        latest = expenses
            .map { DayDistance(from: today, to: $0.date, calendar: calendar) }
            .filter { $0.days <= 0 }
            .max { $0.days < $1.days }
    }
}
