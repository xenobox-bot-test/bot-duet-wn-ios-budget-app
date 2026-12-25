import Foundation

enum WallClock {
    static func move(_ date: Date, from source: TimeZone, to target: TimeZone) -> Date {
        guard source.identifier != target.identifier else { return date }
        var sourceCalendar = Calendar(identifier: .gregorian)
        sourceCalendar.timeZone = source
        var targetCalendar = Calendar(identifier: .gregorian)
        targetCalendar.timeZone = target
        let parts = sourceCalendar.dateComponents(
            [.era, .year, .month, .day, .hour, .minute, .second, .nanosecond],
            from: date
        )
        return targetCalendar.date(from: parts) ?? date
    }

    static func move(_ date: Date, fromZoneNamed identifier: String?, to target: TimeZone) -> Date {
        move(date, from: identifier.flatMap(TimeZone.init(identifier:)) ?? target, to: target)
    }
}
