import Foundation

struct WeekdaySpending: Equatable, Identifiable, Sendable {
    let number: Int
    let expenseCount: Int
    let dayCount: Int
    let totals: [Money]

    var id: Int { number }

    var averages: [Money] {
        guard dayCount > 1 else { return [] }
        return totals.map { Money(minorUnits: $0.minorUnits / dayCount, currency: $0.currency) }
    }

    static func week(
        of expenses: [ValidExpense], in period: Range<Date>, calendar: Calendar
    ) throws -> [WeekdaySpending] {
        let spent = expenses.filter { period.contains($0.spentAt) }
        guard let first = spent.map(\.spentAt).min() else { return [] }
        let days = dayCounts(from: first, to: period.upperBound, calendar: calendar)
        let groups = Dictionary(grouping: spent) { calendar.component(.weekday, from: $0.spentAt) }
        return try (0..<7).map { offset in
            let number = (calendar.firstWeekday - 1 + offset) % 7 + 1
            let group = groups[number] ?? []
            return WeekdaySpending(
                number: number,
                expenseCount: group.count,
                dayCount: days[number] ?? 0,
                totals: try SpendingCalculator.totalsByCurrency(of: group.map(\.money))
            )
        }
    }

    static func share(of weekday: WeekdaySpending, in week: [WeekdaySpending]) -> Double? {
        guard
            Set(week.flatMap(\.totals).map(\.currency)).count == 1,
            let largest = week.compactMap(\.totals.first?.minorUnits).max(), largest > 0
        else { return nil }
        return Double(max(weekday.totals.first?.minorUnits ?? 0, 0)) / Double(largest)
    }

    private static func dayCounts(from first: Date, to end: Date, calendar: Calendar) -> [Int: Int] {
        var counts: [Int: Int] = [:]
        var day = calendar.startOfDay(for: first)
        while day < end {
            counts[calendar.component(.weekday, from: day), default: 0] += 1
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = calendar.startOfDay(for: next)
        }
        return counts
    }
}
