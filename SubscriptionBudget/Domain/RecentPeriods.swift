import Foundation

enum RecentPeriods {
    static func starts(
        of component: Calendar.Component,
        endingAt date: Date,
        count: Int,
        calendar: Calendar
    ) -> [Date] {
        guard let start = calendar.dateInterval(of: component, for: date)?.start else { return [] }
        return (0..<count).compactMap { calendar.date(byAdding: component, value: -$0, to: start) }
    }
}
