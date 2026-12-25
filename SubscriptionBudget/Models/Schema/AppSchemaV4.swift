import SwiftData

enum AppSchemaV4: VersionedSchema {
    static let versionIdentifier = Schema.Version(4, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Expense.self, RecurringSubscription.self, CategoryBudget.self]
    }
}
