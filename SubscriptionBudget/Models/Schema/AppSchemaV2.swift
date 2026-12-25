import SwiftData

enum AppSchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        [AppSchemaV1.Expense.self, AppSchemaV1.RecurringSubscription.self, CategoryBudget.self]
    }

    @Model
    final class CategoryBudget {
        @Attribute(.unique) var categoryCode: String = "other"
        var limitMinorUnits: Int = 0
        var currencyCode: String = "KRW"

        init(categoryCode: String, limitMinorUnits: Int) {
            self.categoryCode = categoryCode
            self.limitMinorUnits = limitMinorUnits
        }
    }
}
