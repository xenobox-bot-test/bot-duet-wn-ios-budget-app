import Foundation
import Observation

struct MonthlyReminder: Equatable, Sendable {
    static let identifier = "summary-monthly"
    static let time = DateComponents(day: 1, hour: 9, minute: 0)
}

@MainActor
@Observable
final class SummaryReminder {
    static let key = "summaryReminder"

    private(set) var isOn: Bool

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let center: any ReminderCenter

    init(defaults: UserDefaults, center: any ReminderCenter) {
        self.defaults = defaults
        self.center = center
        isOn = defaults.bool(forKey: Self.key)
    }

    func turnOn() async -> Bool {
        guard await center.requestAuthorization() else { return false }
        await change(to: true)
        return true
    }

    func turnOff() async {
        await change(to: false)
    }

    func renew() async {
        guard isOn else { return }
        await apply()
    }

    private func change(to isOn: Bool) async {
        self.isOn = isOn
        defaults.set(isOn, forKey: Self.key)
        await apply()
    }

    private func apply() async {
        var applied: Bool
        repeat {
            applied = isOn
            if applied {
                try? await center.add(MonthlyReminder())
            } else {
                await center.remove([MonthlyReminder.identifier])
            }
        } while applied != isOn
    }
}
