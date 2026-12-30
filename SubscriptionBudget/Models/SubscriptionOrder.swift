import Foundation

enum SubscriptionOrder: String, CaseIterable, Hashable, Sendable {
    case nextPayment
    case yearlyCost
}

extension RecurringSubscription {
    static func mostExpensiveFirst(_ subscriptions: [RecurringSubscription]) -> [RecurringSubscription] {
        subscriptions
            .map { (subscription: $0, cost: try? $0.charge().yearlyCost()) }
            .sorted { rank($0.subscription, $0.cost) < rank($1.subscription, $1.cost) }
            .map { $0.subscription }
    }

    private static func rank(
        _ subscription: RecurringSubscription,
        _ cost: Money?
    ) -> (Int, Int, Int, String) {
        let currency = cost.flatMap { Currency.allCases.firstIndex(of: $0.currency) } ?? Currency.allCases.count
        return (subscription.isActive ? 0 : 1, currency, -(cost?.minorUnits ?? 0), subscription.name)
    }
}
