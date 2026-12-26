import Foundation

struct MonthComparison: Equatable, Sendable {
    let previousMonth: Date
    let lastDay: Date?
    let differences: [Money]

    init?(
        expenses: [DatedAmount],
        subscriptions: [PlannedSubscription],
        category: SpendingCategory? = nil,
        monthOf month: Date,
        today: Date,
        calendar: Calendar
    ) throws {
        guard
            let current = calendar.dateInterval(of: .month, for: month),
            let previousStart = calendar.date(byAdding: .month, value: -1, to: current.start),
            let previous = calendar.dateInterval(of: .month, for: previousStart),
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today)),
            current.start < tomorrow
        else { return nil }

        var currentEnd = current.end, previousEnd = previous.end
        var lastDay: Date?
        if tomorrow < current.end {
            let day = calendar.component(.day, from: today)
            currentEnd = tomorrow
            if let end = calendar.date(byAdding: .day, value: day, to: previous.start), end < previous.end {
                previousEnd = end
                lastDay = calendar.date(byAdding: .day, value: day - 1, to: previous.start)
            }
        }

        func amounts(from start: Date, to end: Date) -> [Money] {
            let payments = MonthlyPlan(subscriptions: subscriptions, monthOf: start, calendar: calendar).payments
                .filter { category == nil || $0.category == category }
            return expenses.filter { start <= $0.date && $0.date < end }.map(\.money)
                + payments.filter { $0.date < end }.map(\.money)
        }

        let before = amounts(from: previous.start, to: previousEnd)
        guard before.contains(where: { $0.minorUnits != 0 }) else { return nil }
        let refunds = before.map { Money(minorUnits: -$0.minorUnits, currency: $0.currency) }
        previousMonth = previous.start
        self.lastDay = lastDay
        differences = try SpendingCalculator.totalsByCurrency(
            of: amounts(from: current.start, to: currentEnd) + refunds
        )
    }
}
