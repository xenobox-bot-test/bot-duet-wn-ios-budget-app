import Foundation

struct NoSpendDays: Equatable, Sendable {
    let count: Int
    let streak: Int

    init?(spentOn dates: [Date], since first: Date, monthOf month: Date, today: Date, calendar: Calendar) {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return nil }
        let startOfToday = calendar.startOfDay(for: today)
        var day = max(interval.start, calendar.startOfDay(for: first))
        let end = min(interval.end, startOfToday)
        let spent = Set(dates.map { calendar.startOfDay(for: $0) })
        var count = 0, streak = 0
        while day < end {
            if spent.contains(day) {
                streak = 0
            } else {
                count += 1
                streak += 1
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { return nil }
            day = calendar.startOfDay(for: next)
        }
        guard count > 0 else { return nil }
        self.count = count
        let isCurrent = interval.start <= today && today < interval.end
        self.streak = isCurrent && !spent.contains(startOfToday) ? streak : 0
    }
}
