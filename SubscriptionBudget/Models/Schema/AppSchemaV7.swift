import Foundation
import SwiftData

enum AppSchemaV7: VersionedSchema {
    static let versionIdentifier = Schema.Version(7, 0, 0)

    static var models: [any PersistentModel.Type] {
        [AppSchemaV1.Expense.self, AppSchemaV6.RecurringSubscription.self, CategoryBudget.self]
    }

    @Model
    final class CategoryBudget {
        @Attribute(.unique) var categoryCode: String = "other"
        var limitMinorUnits: Int = 0
        var currencyCode: String = "KRW"
        var hasLimit: Bool = true
        var pastLimits: [PastLimit] = []

        init(categoryCode: String, limitMinorUnits: Int) {
            self.categoryCode = categoryCode
            self.limitMinorUnits = limitMinorUnits
        }
    }
}
