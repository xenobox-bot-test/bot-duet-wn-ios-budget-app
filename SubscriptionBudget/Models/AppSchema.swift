import SwiftData

enum AppSchema {
    static let models: [any PersistentModel.Type] = [
        Expense.self,
        RecurringSubscription.self,
        CategoryBudget.self
    ]
}
