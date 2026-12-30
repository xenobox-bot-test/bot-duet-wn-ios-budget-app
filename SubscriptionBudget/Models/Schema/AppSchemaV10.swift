import SwiftData

enum AppSchemaV10: VersionedSchema {
    static let versionIdentifier = Schema.Version(10, 0, 0)

    static var models: [any PersistentModel.Type] {
        [AppSchemaV8.Expense.self, RecurringSubscription.self, CategoryBudget.self]
    }
}
