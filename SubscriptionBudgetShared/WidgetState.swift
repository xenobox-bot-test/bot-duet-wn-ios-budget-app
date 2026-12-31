import Foundation

enum WidgetState: Equatable, Sendable {
    struct Upcoming: Equatable, Sendable {
        let name: String
        let amount: String
        let distance: String
    }

    case empty
    case hidden
    case shown(total: String?, budget: String?, payments: [Upcoming])

    init(snapshot: WidgetSnapshot?, at date: Date, calendar: Calendar) {
        guard let snapshot else {
            self = .empty
            return
        }
        guard let content = snapshot.content else {
            self = .hidden
            return
        }
        let isCurrent = content.month.start <= date && date < content.month.end
        let start = calendar.startOfDay(for: date)
        self = .shown(
            total: isCurrent ? content.total : nil,
            budget: isCurrent ? content.budget : nil,
            payments: content.payments.filter { $0.date >= start }.map {
                Upcoming(
                    name: $0.name,
                    amount: $0.amount,
                    distance: DayDistance(from: date, to: $0.date, calendar: calendar).displayText
                )
            }
        )
    }

    var showsAmounts: Bool {
        if case .shown = self { true } else { false }
    }

    var lockScreenLines: [String] {
        switch self {
        case .empty: ["앱을 열면 예산이 보여요"]
        case .hidden: ["앱 잠금으로 금액을 숨겼어요"]
        case .shown(nil, _, _): ["앱을 열면 새로 보여요"]
        case .shown(let total?, let budget, let payments):
            [budget, "이번 달 \(total)"].compactMap { $0 }
                + payments.prefix(1).map { "\($0.distance) \($0.name) \($0.amount)" }
        }
    }

    static func changeDates(after date: Date, calendar: Calendar) -> [Date] {
        let start = calendar.startOfDay(for: date)
        return [date] + (1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }
}
