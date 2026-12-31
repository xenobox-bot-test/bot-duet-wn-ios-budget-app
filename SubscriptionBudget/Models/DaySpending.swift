import Foundation

struct DaySpending: Equatable, Sendable {
    let count: Int
    let totals: [Money]

    init?(expenses: [Expense], on day: Date, calendar: Calendar) throws {
        let spent = expenses.spent(on: day, calendar: calendar)
        guard !spent.isEmpty else { return nil }
        count = spent.count
        totals = try SpendingCalculator.totalsByCurrency(of: spent.map { try $0.money() })
    }
}

extension [Expense] {
    func spent(onWeekday weekday: Int, in period: Range<Date>, calendar: Calendar) -> [Expense] {
        filter {
            let day = $0.spentDate(in: calendar)
            return period.contains(day) && calendar.component(.weekday, from: day) == weekday
        }
        .sorted { ($0.spentAt, $1.title) > ($1.spentAt, $0.title) }
    }

    func spent(on day: Date, calendar: Calendar) -> [Expense] {
        let margin = 3.0 * 24 * 60 * 60
        return filter {
            abs($0.spentAt.timeIntervalSince(day)) < margin
                && calendar.isDate($0.spentDate(in: calendar), inSameDayAs: day)
        }
    }
}
