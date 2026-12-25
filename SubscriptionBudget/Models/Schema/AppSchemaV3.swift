import SwiftData

enum AppSchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Expense.self, RecurringSubscription.self, CategoryBudget.self]
    }
}
