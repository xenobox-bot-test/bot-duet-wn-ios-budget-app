import SwiftData
import SwiftUI

@main
struct SubscriptionBudgetApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [Expense.self, RecurringSubscription.self])
    }
}
