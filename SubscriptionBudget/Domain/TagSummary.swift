import Foundation

struct TagSummary: Equatable, Sendable {
    struct CategoryTotal: Equatable, Identifiable, Sendable {
        let category: SpendingCategory
        let totals: [Money]

        var id: SpendingCategory { category }
    }

    static let longestTrip = 31

    let firstDay: Date
    let lastDay: Date
    let dayCount: Int
    let dailyAverage: [Money]
    let categories: [CategoryTotal]

    init?(expenses: [ValidExpense], calendar: Calendar) throws {
        let dates = expenses.map(\.spentAt)
        guard let first = dates.min(), let last = dates.max() else { return nil }
        firstDay = calendar.startOfDay(for: first)
        lastDay = calendar.startOfDay(for: last)
        let days = DayDistance(from: firstDay, to: lastDay, calendar: calendar).days + 1
        dayCount = days
        if (2...Self.longestTrip).contains(days) {
            dailyAverage = try SpendingCalculator.totalsByCurrency(of: expenses.map(\.money))
                .map { Money(minorUnits: $0.minorUnits / days, currency: $0.currency) }
                .filter { $0.minorUnits > 0 }
        } else {
            dailyAverage = []
        }
        categories = try SpendingCategory.allCases.compactMap { category -> CategoryTotal? in
            let matching = expenses.filter { $0.category == category }
            guard !matching.isEmpty else { return nil }
            return CategoryTotal(
                category: category,
                totals: try SpendingCalculator.totalsByCurrency(of: matching.map(\.money))
            )
        }.largestFirst { $0.totals }
    }
}
