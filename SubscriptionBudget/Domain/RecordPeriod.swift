import Foundation

enum RecordPeriod: CaseIterable, Hashable, Sendable {
    case all
    case lastSevenDays
    case thisMonth
    case lastMonth
    case lastThreeMonths
    case thisYear
    case lastYear

    func range(today: Date, calendar: Calendar) -> Range<Date>? {
        switch self {
        case .all: nil
        case .lastSevenDays: range(of: .day, from: -6, through: 0, today: today, calendar: calendar)
        case .thisMonth: range(of: .month, from: 0, through: 0, today: today, calendar: calendar)
        case .lastMonth: range(of: .month, from: -1, through: -1, today: today, calendar: calendar)
        case .lastThreeMonths: range(of: .month, from: -2, through: 0, today: today, calendar: calendar)
        case .thisYear: range(of: .year, from: 0, through: 0, today: today, calendar: calendar)
        case .lastYear: range(of: .year, from: -1, through: -1, today: today, calendar: calendar)
        }
    }

    private func range(
        of component: Calendar.Component,
        from first: Int,
        through last: Int,
        today: Date,
        calendar: Calendar
    ) -> Range<Date>? {
        guard
            let start = calendar.dateInterval(of: component, for: today)?.start,
            let from = calendar.date(byAdding: component, value: first, to: start),
            let until = calendar.date(byAdding: component, value: last + 1, to: start),
            from < until
        else { return nil }
        return from..<until
    }
}
