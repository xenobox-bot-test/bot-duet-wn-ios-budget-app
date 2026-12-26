import Observation
import UIKit

@MainActor
@Observable
final class QuickActions {
    enum Action: String {
        case addExpense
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
        guard !isPresenting, let action = Action(rawValue: item.type) else { return false }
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

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        let isPresenting = windowScene.windows.contains {
            $0.rootViewController?.presentedViewController != nil
        }
        completionHandler(QuickActions.shared.request(shortcutItem, whilePresenting: isPresenting))
    }
}
