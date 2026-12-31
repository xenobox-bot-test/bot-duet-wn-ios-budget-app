import Foundation
import SwiftData

@MainActor
struct BackupStore {
    let context: ModelContext
    let defaults: UserDefaults

    func backup() throws -> Backup {
        try Backup(
            expenses: context.fetch(FetchDescriptor<Expense>(sortBy: [SortDescriptor(\.spentAt)]))
                .map(DeletedExpense.init),
            subscriptions: context.fetch(
                FetchDescriptor<RecurringSubscription>(sortBy: [SortDescriptor(\.startedAt)])
            ).map(DeletedSubscription.init),
            budgets: context.fetch(FetchDescriptor<CategoryBudget>(sortBy: [SortDescriptor(\.categoryCode)]))
                .map(KeptBudget.init),
            settings: Dictionary(uniqueKeysWithValues: Backup.settingKeys.compactMap { key in
                setting(key).map { (key, $0) }
            })
        )
    }

    func missing(from backup: Backup) throws -> Backup {
        var expenses = Set(try context.fetch(FetchDescriptor<Expense>()).map(\.id))
        var subscriptions = Set(try context.fetch(FetchDescriptor<RecurringSubscription>()).map(\.id))
        var budgets = Set(try context.fetch(FetchDescriptor<CategoryBudget>()).map(\.categoryCode))
        return Backup(
            expenses: backup.expenses.filter { expenses.insert($0.id).inserted },
            subscriptions: backup.subscriptions.filter { subscriptions.insert($0.id).inserted },
            budgets: backup.budgets.filter { budgets.insert($0.categoryCode).inserted },
            settings: backup.settings.filter {
                Backup.settingKeys.contains($0.key) && !$0.value.isEmpty && setting($0.key) == nil
            }
        )
    }

    @discardableResult
    func restore(_ backup: Backup) throws -> Backup {
        let missing = try missing(from: backup)
        missing.expenses.forEach { context.insert($0.expense()) }
        missing.subscriptions.forEach { context.insert($0.subscription()) }
        missing.budgets.forEach { context.insert($0.budget()) }
        try context.saveOrRollback()
        missing.settings.forEach { defaults.set($0.value, forKey: $0.key) }
        return missing
    }

    private func setting(_ key: String) -> String? {
        defaults.string(forKey: key).flatMap { $0.isEmpty ? nil : $0 }
    }
}
