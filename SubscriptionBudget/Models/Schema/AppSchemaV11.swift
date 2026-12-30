import SwiftData

enum AppSchemaV11: VersionedSchema {
    static let versionIdentifier = Schema.Version(11, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Expense.self, RecurringSubscription.self, CategoryBudget.self]
    }
}
