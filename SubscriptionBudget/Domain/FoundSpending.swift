import Foundation

struct FoundSpending: Equatable, Sendable {
    static let smallestDayCount = 3

    let average: Money
    let latest: DayDistance?
    let interval: Int?

    init?(expenses: [DatedAmount], today: Date, calendar: Calendar) {
        guard
            expenses.count > 1,
            let totals = try? SpendingCalculator.totalsByCurrency(of: expenses.map(\.money)),
            totals.count == 1
        else { return nil }
        average = Money(minorUnits: totals[0].minorUnits / expenses.count, currency: totals[0].currency)
        let days = Set(
            expenses.map { DayDistance(from: today, to: $0.date, calendar: calendar).days }.filter { $0 <= 0 }
        )
        latest = days.max().map { DayDistance(days: $0) }
        if days.count >= Self.smallestDayCount, let first = days.min(), let last = days.max() {
            interval = Int((Double(last - first) / Double(days.count - 1)).rounded())
        } else {
            interval = nil
        }
    }

    func sentence(locale: Locale) -> String {
        var parts = ["한 번에 평균 \(average.formatted(locale: locale))"]
        if let interval {
            parts.append(interval > 1 ? "약 \(interval)일마다" : "거의 날마다")
        }
        if let latest {
            parts.append("마지막은 \(latest.displayText)")
        }
        return parts.joined(separator: ", ")
    }
}
