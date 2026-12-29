import Foundation
import SwiftData

enum AppSchemaV9: VersionedSchema {
    static let versionIdentifier = Schema.Version(9, 0, 0)

    static var models: [any PersistentModel.Type] {
        [AppSchemaV8.Expense.self, RecurringSubscription.self, AppSchemaV7.CategoryBudget.self]
    }

    @Model
    final class RecurringSubscription {
        @Attribute(.unique) var id: UUID = UUID()
        var name: String = ""
        var amountMinorUnits: Int = 0
        var currencyCode: String = "KRW"
        var billingCycleCode: String = "monthly"
        var startedAt: Date = Date.distantPast
        var nextRenewalAt: Date = Date.distantPast
        var categoryCode: String = "other"
        var isActive: Bool = true
        var pausedAt: Date?
        var pauses: [PausePeriod] = []
        var pastTerms: [PastTerms] = []
        var pastCategories: [PastCategory] = []
        var timeZoneIdentifier: String?
        var reminderDaysBefore: Int?

        init(id: UUID, name: String, amountMinorUnits: Int, startedAt: Date, nextRenewalAt: Date) {
            self.id = id
            self.name = name
            self.amountMinorUnits = amountMinorUnits
            self.startedAt = startedAt
            self.nextRenewalAt = nextRenewalAt
        }
    }
}
