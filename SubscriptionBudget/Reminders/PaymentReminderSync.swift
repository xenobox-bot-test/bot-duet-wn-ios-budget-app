import SwiftData
import SwiftUI

struct PaymentReminderSync: ViewModifier {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.reminderCenter) private var center
    @Environment(AppLock.self) private var lock
    @Environment(RecordReminder.self) private var recordReminder
    @Environment(SummaryReminder.self) private var summaryReminder
    @AppStorage(ReminderPlanner.minutesKey) private var minutes = ReminderPlanner.usualMinutes
    @Query private var subscriptions: [RecurringSubscription]
    @State private var scheduler = ReminderScheduler()

    func body(content: Content) -> some View {
        content
            .task {
                await recordReminder.renew()
                await summaryReminder.renew()
            }
            .onChange(of: sources, initial: true) { schedule() }
            .onChange(of: lock.isEnabled) { schedule() }
            .onChange(of: limit) { schedule() }
            .onChange(of: minutes) { schedule() }
            .onChange(of: scenePhase) {
                if scenePhase == .active { schedule() }
            }
            .onReceive(
                NotificationCenter.default.publisher(
                    for: UIApplication.significantTimeChangeNotification
                )
            ) { _ in schedule() }
    }

    private var sources: [ReminderSource] {
        subscriptions.compactMap { $0.reminderSource(in: calendar) }
    }

    private var limit: Int {
        ReminderPlanner.systemLimit - (recordReminder.daily == nil ? 0 : 1) - (summaryReminder.isOn ? 1 : 0)
    }

    private func schedule() {
        scheduler.replaceAll(
            with: ReminderPlanner(
                calendar: calendar,
                locale: locale,
                showsAmounts: !lock.isEnabled,
                minutes: minutes
            )
            .reminders(for: sources, after: .now, limit: limit),
            in: center,
            calendar: calendar
        )
    }
}
