import Foundation

enum ReminderTiming: Int, CaseIterable, Hashable, Sendable {
    case sameDay = 0
    case oneDayBefore = 1
    case threeDaysBefore = 3
    case oneWeekBefore = 7
}

struct ReminderSource: Equatable, Sendable {
    let id: UUID
    let name: String
    let money: Money
    let timing: ReminderTiming
    let schedule: RenewalSchedule
}

struct PaymentReminder: Equatable, Sendable {
    static let identifierPrefix = "payment-"

    let identifier: String
    let title: String
    let body: String
    let fireAt: Date
}

struct ReminderPlanner {
    static let systemLimit = 64
    static let minutesKey = "paymentReminderMinutes"
    static let usualMinutes = 9 * 60

    let calendar: Calendar
    var locale = Locale.current
    var showsAmounts = true
    var minutes = ReminderPlanner.usualMinutes

    static func valid(_ minutes: Int) -> Int {
        (0..<24 * 60).contains(minutes) ? minutes : usualMinutes
    }

    func reminders(
        for sources: [ReminderSource],
        after now: Date,
        limit: Int = systemLimit
    ) -> [PaymentReminder] {
        let planned = sources
            .flatMap { reminders(for: $0, after: now) }
            .sorted { ($0.fireAt, $0.identifier) < ($1.fireAt, $1.identifier) }
        return Array(planned.prefix(limit))
    }

    private func reminders(for source: ReminderSource, after now: Date) -> [PaymentReminder] {
        guard let lastDay = calendar.date(byAdding: .year, value: 1, to: now) else { return [] }
        var reminders: [PaymentReminder] = []
        var day = now
        while true {
            let payment = source.schedule.nextPayment(onOrAfter: day, calendar: calendar)
            if let reminder = reminder(for: source, payment: payment), reminder.fireAt > now {
                guard payment <= lastDay || reminders.isEmpty else { return reminders }
                reminders.append(reminder)
            }
            guard
                payment <= lastDay,
                let next = calendar.date(byAdding: .day, value: 1, to: payment),
                next > day
            else { return reminders }
            day = next
        }
    }

    private func reminder(for source: ReminderSource, payment: Date) -> PaymentReminder? {
        let start = Self.valid(minutes)
        guard
            let day = calendar.date(byAdding: .day, value: -source.timing.rawValue, to: payment),
            let fireAt = calendar.date(bySettingHour: start / 60, minute: start % 60, second: 0, of: day)
        else { return nil }
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            .month()
            .day()
        let date = payment.formatted(style)
        let when = switch source.timing {
        case .sameDay: "오늘(\(date))"
        case .oneDayBefore: "내일(\(date))"
        case .threeDaysBefore, .oneWeekBefore: "\(source.timing.rawValue)일 뒤(\(date))"
        }
        let amount = showsAmounts ? " \(source.money.formatted(locale: locale))" : ""
        return PaymentReminder(
            identifier: "\(PaymentReminder.identifierPrefix)\(source.id.uuidString)-\(dayCode(payment))",
            title: source.name,
            body: "\(when)\(amount) 결제돼요.",
            fireAt: fireAt
        )
    }

    private func dayCode(_ date: Date) -> Int {
        let day = calendar.component(.day, from: date)
        return MonthIndex.of(date, calendar: calendar) * 100 + day
    }
}
