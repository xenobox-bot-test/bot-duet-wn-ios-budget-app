import Foundation

struct DayDistance: Equatable, Sendable {
    let days: Int

    init(from today: Date, to date: Date, calendar: Calendar) {
        days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: today),
            to: calendar.startOfDay(for: date)
        ).day ?? 0
    }

    init(days: Int) {
        self.days = days
    }

    var displayText: String {
        switch days {
        case ..<0: "\(-days)일 전"
        case 0: "오늘"
        case 1: "내일"
        default: "\(days)일 뒤"
        }
    }
}
