import Foundation

@MainActor
final class ReminderScheduler {
    private var latest: Task<Void, Never>?

    @discardableResult
    func replaceAll(
        with reminders: [PaymentReminder],
        in center: any ReminderCenter,
        calendar: Calendar
    ) -> Task<Void, Never> {
        let previous = latest
        previous?.cancel()
        let task = Task {
            await previous?.value
            guard !Task.isCancelled else { return }
            await Self.replace(with: reminders, in: center, calendar: calendar)
        }
        latest = task
        return task
    }

    private static func replace(
        with reminders: [PaymentReminder],
        in center: any ReminderCenter,
        calendar: Calendar
    ) async {
        let wanted = await center.isAuthorized() ? reminders : []
        let identifiers = Set(wanted.map(\.identifier))
        let stale = await center.pendingIdentifiers().filter {
            $0.hasPrefix(PaymentReminder.identifierPrefix) && !identifiers.contains($0)
        }
        if !stale.isEmpty {
            await center.remove(stale)
        }
        for reminder in wanted {
            guard !Task.isCancelled else { return }
            try? await center.add(reminder, calendar: calendar)
        }
    }
}
