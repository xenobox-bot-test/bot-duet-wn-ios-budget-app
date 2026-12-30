import SwiftUI
import UserNotifications

protocol ReminderCenter: Sendable {
    func requestAuthorization() async -> Bool
    func isAuthorized() async -> Bool
    func pendingIdentifiers() async -> [String]
    func remove(_ identifiers: [String]) async
    func add(_ reminder: PaymentReminder, calendar: Calendar) async throws
    func add(_ reminder: DailyReminder) async throws
    func add(_ reminder: MonthlyReminder) async throws
}

struct SystemReminderCenter: ReminderCenter {
    func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func isAuthorized() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return [.authorized, .provisional, .ephemeral].contains(settings.authorizationStatus)
    }

    func pendingIdentifiers() async -> [String] {
        await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier)
    }

    func remove(_ identifiers: [String]) async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: identifiers
        )
    }

    func add(_ reminder: PaymentReminder, calendar: Calendar) async throws {
        try await UNUserNotificationCenter.current().add(Self.request(reminder, calendar: calendar))
    }

    func add(_ reminder: DailyReminder) async throws {
        try await UNUserNotificationCenter.current().add(Self.request(reminder))
    }

    func add(_ reminder: MonthlyReminder) async throws {
        try await UNUserNotificationCenter.current().add(Self.request(reminder))
    }

    static func request(_ reminder: MonthlyReminder) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = "지난달에 얼마나 썼을까요?"
        content.body = "눌러서 지난달 요약을 확인해 보세요."
        content.sound = .default
        return UNNotificationRequest(
            identifier: MonthlyReminder.identifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: MonthlyReminder.time, repeats: true)
        )
    }

    static func request(_ reminder: DailyReminder) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = "오늘 쓴 돈을 적었나요?"
        content.body = "아직이라면 지금 적어 두세요."
        content.sound = .default
        return UNNotificationRequest(
            identifier: DailyReminder.identifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(
                dateMatching: DateComponents(hour: reminder.hour, minute: reminder.minute), repeats: true
            )
        )
    }

    static func request(_ reminder: PaymentReminder, calendar: Calendar) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        var components = gregorian.dateComponents(
            [.year, .month, .day, .hour, .minute], from: reminder.fireAt
        )
        components.calendar = Calendar(identifier: .gregorian)
        return UNNotificationRequest(
            identifier: reminder.identifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        )
    }
}

extension EnvironmentValues {
    @Entry var reminderCenter: any ReminderCenter = SystemReminderCenter()
}

#if DEBUG
struct UITestReminderCenter: ReminderCenter {
    let isAllowed: Bool

    func requestAuthorization() async -> Bool { isAllowed }
    func isAuthorized() async -> Bool { isAllowed }
    func pendingIdentifiers() async -> [String] { [] }
    func remove(_ identifiers: [String]) async {}
    func add(_ reminder: PaymentReminder, calendar: Calendar) async throws {}
    func add(_ reminder: DailyReminder) async throws {}
    func add(_ reminder: MonthlyReminder) async throws {}
}
#endif

enum AppReminderCenter {
    static func make() -> any ReminderCenter {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if environment["UITEST_STORE"] != nil {
            return UITestReminderCenter(isAllowed: environment["UITEST_REMINDERS_ALLOWED"] != nil)
        }
        #endif
        return SystemReminderCenter()
    }
}
