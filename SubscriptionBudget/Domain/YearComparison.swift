import Foundation

struct YearComparison: Equatable, Sendable {
    let previousYear: Date
    let lastDay: Date?
    let differences: [Money]

    init?(
        expenses: [DatedItem],
        subscriptions: [PlannedSubscription],
        yearOf date: Date,
        today: Date,
        calendar: Calendar
    ) throws {
        guard
            let year = calendar.dateInterval(of: .year, for: date),
            year.start <= today,
            let previousStart = calendar.date(byAdding: .year, value: -1, to: year.start),
            let secondMonth = calendar.date(byAdding: .month, value: 1, to: previousStart),
            expenses.contains(where: { $0.date < secondMonth }),
            let sameDay = calendar.date(byAdding: .year, value: -1, to: today)
        else { return nil }
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today)) ?? today
        let isUnfinished = tomorrow < year.end
        let current = try YearSummary(
            expenses: expenses,
            subscriptions: subscriptions,
            yearOf: date,
            today: today,
            calendar: calendar
        )
        let previous = try YearSummary(
            expenses: expenses,
            subscriptions: subscriptions,
            yearOf: previousStart,
            today: isUnfinished ? sameDay : today,
            calendar: calendar
        )
        guard previous.totals.contains(where: { $0.minorUnits != 0 }) else { return nil }
        previousYear = previousStart
        lastDay = isUnfinished ? calendar.startOfDay(for: sameDay) : nil
        differences = try SpendingCalculator.totalsByCurrency(
            of: current.totals
                + previous.totals.map { Money(minorUnits: -$0.minorUnits, currency: $0.currency) }
        )
    }
}
