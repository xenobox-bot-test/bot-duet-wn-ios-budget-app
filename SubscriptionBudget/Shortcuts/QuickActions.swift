import Observation
import UIKit
import UserNotifications

@MainActor
@Observable
final class QuickActions {
    enum Action: String {
        case addExpense
        case lastMonthSummary
    }

    static let shared = QuickActions()

    static var items: [UIApplicationShortcutItem] {
        [
            UIApplicationShortcutItem(
                type: Action.addExpense.rawValue,
                localizedTitle: "지출 추가",
                localizedSubtitle: nil,
                icon: UIApplicationShortcutIcon(systemImageName: "plus.circle")
            )
        ]
    }

    private(set) var requested: Action?

    @discardableResult
    func request(_ item: UIApplicationShortcutItem, whilePresenting isPresenting: Bool = false) -> Bool {
        request(Action(rawValue: item.type), whilePresenting: isPresenting)
    }

    @discardableResult
    func request(openedNotification identifier: String, whilePresenting isPresenting: Bool = false) -> Bool {
        let action: Action? = switch identifier {
        case DailyReminder.identifier: .addExpense
        case MonthlyReminder.identifier: .lastMonthSummary
        default: nil
        }
        return request(action, whilePresenting: isPresenting)
    }

    @discardableResult
    func request(opened link: URL, whilePresenting isPresenting: Bool = false) -> Bool {
        request(link == WidgetLink.addExpense ? .addExpense : nil, whilePresenting: isPresenting)
    }

    static var isPresenting: Bool {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .contains(where: \.isPresenting)
    }

    private func request(_ action: Action?, whilePresenting isPresenting: Bool) -> Bool {
        guard !isPresenting, let action else { return false }
        requested = action
        return true
    }

    func takeRequest() -> Action? {
        defer { requested = nil }
        return requested
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        application.shortcutItems = QuickActions.items
        UNUserNotificationCenter.current().delegate = self
        #if DEBUG
        if let identifier = ProcessInfo.processInfo.environment["UITEST_OPENED_NOTIFICATION"] {
            QuickActions.shared.request(openedNotification: identifier)
        }
        #endif
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        if let item = options.shortcutItem {
            QuickActions.shared.request(item)
        }
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

extension AppDelegate: UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        QuickActions.shared.request(
            openedNotification: response.notification.request.identifier,
            whilePresenting: QuickActions.isPresenting
        )
        completionHandler()
    }
}

private extension UIWindowScene {
    var isPresenting: Bool {
        windows.contains { $0.rootViewController?.presentedViewController != nil }
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        completionHandler(
            QuickActions.shared.request(shortcutItem, whilePresenting: windowScene.isPresenting)
        )
    }
}
