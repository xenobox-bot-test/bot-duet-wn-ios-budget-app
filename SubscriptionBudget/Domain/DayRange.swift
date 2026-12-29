import Foundation

struct DayRange: Equatable, Sendable {
    var first: Date
    var last: Date

    static func thisMonth(today: Date, calendar: Calendar) -> DayRange {
        DayRange(first: calendar.dateInterval(of: .month, for: today)?.start ?? today, last: today)
    }

    func dates(calendar: Calendar) -> Range<Date>? {
        let start = calendar.startOfDay(for: min(first, last))
        guard let end = calendar.dateInterval(of: .day, for: max(first, last))?.end else { return nil }
        return start..<end
    }
}
