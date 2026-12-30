import Foundation

struct WidgetSnapshot: Codable, Equatable, Sendable {
    struct Payment: Codable, Equatable, Sendable {
        let name: String
        let amount: String
        let date: Date
    }

    struct Content: Codable, Equatable, Sendable {
        let month: DateInterval
        let total: String
        let budget: String?
        let payments: [Payment]
    }

    static let group = "group.com.example.SubscriptionBudget"
    static let kind = "month"
    private static let key = "widgetSnapshot"

    let content: Content?

    static var shared: UserDefaults? { UserDefaults(suiteName: group) }

    init(content: Content?) {
        self.content = content
    }

    init?(savedIn defaults: UserDefaults?) {
        guard
            let data = defaults?.data(forKey: Self.key),
            let saved = try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
        else { return nil }
        self = saved
    }

    func save(in defaults: UserDefaults?) {
        guard let defaults, let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
