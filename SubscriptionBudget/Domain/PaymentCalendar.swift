import Foundation

struct PaymentCalendar: Equatable, Sendable {
    let payments: [PlannedPayment]

    init(subscriptions: [PlannedSubscription], from today: Date, calendar: Calendar) {
        let start = calendar.startOfDay(for: today)
        let firstMonth = calendar.dateInterval(of: .month, for: start)?.start ?? start
        let end = calendar.date(byAdding: .year, value: 1, to: start) ?? start
        payments = (0...12)
            .compactMap { calendar.date(byAdding: .month, value: $0, to: firstMonth) }
            .flatMap { MonthlyPlan(subscriptions: subscriptions, monthOf: $0, calendar: calendar).payments }
            .filter { $0.date >= start && $0.date < end }
    }

    func text(writtenAt now: Date, calendar: Calendar, locale: Locale) -> String {
        let stamp = Self.stamp(now)
        let events = payments.flatMap { payment in
            let day = Self.day(payment.date, calendar: calendar)
            let next = calendar.date(byAdding: .day, value: 1, to: payment.date) ?? payment.date
            return [
                "BEGIN:VEVENT",
                "UID:\(payment.id.uuidString)-\(day)@subscription-budget",
                "DTSTAMP:\(stamp)",
                "DTSTART;VALUE=DATE:\(day)",
                "DTEND;VALUE=DATE:\(Self.day(next, calendar: calendar))",
                "SUMMARY:\(Self.escaped("\(payment.name) \(payment.money.formatted(locale: locale))"))",
                "TRANSP:TRANSPARENT",
                "END:VEVENT"
            ]
        }
        let lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//SubscriptionBudget//KO"]
            + events + ["END:VCALENDAR"]
        return lines.map { Self.folded($0) + "\r\n" }.joined()
    }

    static func folded(_ line: String) -> String {
        var result = "", width = 0
        for character in line {
            let size = String(character).utf8.count
            if width + size > 75 {
                result += "\r\n "
                width = 1
            }
            result.append(character)
            width += size
        }
        return result
    }

    static func escaped(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: ",", with: "\\,")
            .components(separatedBy: .newlines)
            .joined(separator: " ")
    }

    private static func day(_ date: Date, calendar: Calendar) -> String {
        let parts = gregorian(calendar.timeZone).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d%02d%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private static func stamp(_ date: Date) -> String {
        let parts = gregorian(.gmt).dateComponents(
            [.year, .month, .day, .hour, .minute, .second], from: date
        )
        return String(
            format: "%04d%02d%02dT%02d%02d%02dZ",
            parts.year ?? 0, parts.month ?? 0, parts.day ?? 0,
            parts.hour ?? 0, parts.minute ?? 0, parts.second ?? 0
        )
    }

    private static func gregorian(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}
