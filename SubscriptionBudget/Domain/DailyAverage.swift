import Foundation

struct DailyAverage: Equatable, Sendable {
    static let longestSpan = 30
    static let shortestSpan = 7

    let days: Int
    let totals: [Money]

    init?(expenses: [DatedAmount], before day: Date, calendar: Calendar) {
        let end = calendar.startOfDay(for: day)
        guard
            let first = expenses.map(\.date).min(),
            let earliest = calendar.date(byAdding: .day, value: -Self.longestSpan, to: end)
        else { return nil }
        let start = max(earliest, calendar.startOfDay(for: first))
        let span = DayDistance(from: start, to: end, calendar: calendar).days
        guard
            span >= Self.shortestSpan,
            let sums = try? SpendingCalculator.totalsByCurrency(
                of: expenses.filter { $0.date >= start && $0.date < end }.map(\.money)
            )
        else { return nil }
        let averages = sums
            .map { Money(minorUnits: $0.minorUnits / span, currency: $0.currency) }
            .filter { $0.minorUnits > 0 }
        guard !averages.isEmpty else { return nil }
        days = span
        totals = averages
    }
}
