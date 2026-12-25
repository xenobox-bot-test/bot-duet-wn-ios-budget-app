import SwiftData

enum AppSchemaV7: VersionedSchema {
    static let versionIdentifier = Schema.Version(7, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Expense.self, RecurringSubscription.self, CategoryBudget.self]
    }
}
