import Foundation

struct WeekSpending {
    let expenses: [Expense]
    let totals: [Money]
    let differences: [Money]
    let lastDay: Date?

    init?(expenses: [Expense], weekOf date: Date, today: Date, calendar: Calendar) throws {
        guard
            let week = calendar.dateInterval(of: .weekOfYear, for: date),
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today)),
            week.start < tomorrow,
            let previousStart = calendar.date(byAdding: .weekOfYear, value: -1, to: week.start),
            let dayCount = calendar.dateComponents([.day], from: week.start, to: min(week.end, tomorrow)).day,
            let end = calendar.date(byAdding: .day, value: dayCount, to: week.start),
            let previousEnd = calendar.date(byAdding: .day, value: dayCount, to: previousStart),
            let previousLastDay = calendar.date(byAdding: .day, value: dayCount - 1, to: previousStart)
        else { return nil }

        func spent(from start: Date, to end: Date) -> [Expense] {
            let margin = 2.0 * 24 * 60 * 60
            return expenses.filter {
                guard $0.spentAt > start - margin, $0.spentAt < end + margin else { return false }
                let day = $0.spentDate(in: calendar)
                return start <= day && day < end
            }
        }

        self.expenses = spent(from: week.start, to: end)
        let amounts = try self.expenses.map { try $0.money() }
        let before = try spent(from: previousStart, to: previousEnd).map { try $0.money() }
        totals = try SpendingCalculator.totalsByCurrency(of: amounts)
        if before.isEmpty {
            differences = []
        } else {
            let refunds = before.map { Money(minorUnits: -$0.minorUnits, currency: $0.currency) }
            differences = try SpendingCalculator.totalsByCurrency(of: amounts + refunds)
        }
        lastDay = end < week.end ? previousLastDay : nil
    }
}
