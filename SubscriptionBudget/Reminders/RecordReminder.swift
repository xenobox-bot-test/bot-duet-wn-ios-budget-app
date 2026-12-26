import Foundation
import Observation

struct DailyReminder: Equatable, Sendable {
    static let identifier = "record-daily"

    let minutes: Int

    var hour: Int { minutes / 60 }
    var minute: Int { minutes % 60 }
}

@MainActor
@Observable
final class RecordReminder {
    static let key = "recordReminderMinutes"
    static let usualMinutes = 21 * 60

    private(set) var daily: DailyReminder?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let center: any ReminderCenter
    @ObservationIgnored private var latest: Task<Void, Never>?

    init(defaults: UserDefaults, center: any ReminderCenter) {
        self.defaults = defaults
        self.center = center
        daily = (defaults.object(forKey: Self.key) as? Int)
            .flatMap { (0..<24 * 60).contains($0) ? DailyReminder(minutes: $0) : nil }
    }

    static func make(center: any ReminderCenter) -> RecordReminder {
        #if DEBUG
        if
            let store = ProcessInfo.processInfo.environment["UITEST_STORE"],
            let defaults = UserDefaults(suiteName: store)
        {
            return RecordReminder(defaults: defaults, center: center)
        }
        #endif
        return RecordReminder(defaults: .standard, center: center)
    }

    func turnOn() async -> Bool {
        guard await center.requestAuthorization() else { return false }
        await change(to: Self.usualMinutes).value
        return true
    }

    func turnOff() async {
        await change(to: nil).value
    }

    func renew() async {
        guard let daily else { return }
        await change(to: daily.minutes).value
    }

    @discardableResult
    func change(to minutes: Int?) -> Task<Void, Never> {
        let wanted = minutes.map(DailyReminder.init)
        daily = wanted
        defaults.set(minutes, forKey: Self.key)
        let previous = latest
        let center = center
        let task = Task {
            await previous?.value
            if let wanted {
                try? await center.add(wanted)
            } else {
                await center.remove([DailyReminder.identifier])
            }
        }
        latest = task
        return task
    }
}
