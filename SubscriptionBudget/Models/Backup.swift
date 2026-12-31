import Foundation

enum BackupError: Error, Equatable {
    case notABackup
    case fromANewerApp
    case damaged
}

struct KeptBudget: Codable, Equatable, Sendable {
    let categoryCode: String
    let hasLimit: Bool
    let limitMinorUnits: Int
    let currencyCode: String
    let pastLimits: [PastLimit]

    init(_ budget: CategoryBudget) {
        categoryCode = budget.categoryCode
        hasLimit = budget.hasLimit
        limitMinorUnits = budget.limitMinorUnits
        currencyCode = budget.currencyCode
        pastLimits = budget.pastLimits
    }

    func budget() -> CategoryBudget {
        let budget = CategoryBudget(scope: .total)
        budget.categoryCode = categoryCode
        budget.hasLimit = hasLimit
        budget.limitMinorUnits = limitMinorUnits
        budget.currencyCode = currencyCode
        budget.pastLimits = pastLimits
        return budget
    }
}

struct Backup: Codable, Equatable, Sendable {
    private struct Header: Decodable {
        let format: String
        let version: Int
    }

    static let formatName = "subscription-budget-backup"
    static let latestVersion = 1
    static let largestFileSize = 300_000_000
    static let settingKeys = [MonthlyIncome.key, MonthlyIncome.savingGoalKey, WonRates.key]

    let format: String
    let version: Int
    let expenses: [DeletedExpense]
    let subscriptions: [DeletedSubscription]
    let budgets: [KeptBudget]
    let settings: [String: String]

    init(
        expenses: [DeletedExpense],
        subscriptions: [DeletedSubscription],
        budgets: [KeptBudget],
        settings: [String: String]
    ) {
        format = Self.formatName
        version = Self.latestVersion
        self.expenses = expenses
        self.subscriptions = subscriptions
        self.budgets = budgets
        self.settings = settings
    }

    init(reading data: Data) throws {
        let decoder = JSONDecoder()
        guard
            let header = try? decoder.decode(Header.self, from: data),
            header.format == Self.formatName
        else { throw BackupError.notABackup }
        guard header.version <= Self.latestVersion else { throw BackupError.fromANewerApp }
        guard
            let backup = try? decoder.decode(Backup.self, from: data),
            backup.hasOnlyReadableRecords
        else { throw BackupError.damaged }
        self = backup
    }

    static func read(_ url: URL) async throws -> Backup {
        try Backup(reading: ImportSource.contents(of: url, upTo: largestFileSize))
    }

    func data() throws -> Data {
        try JSONEncoder().encode(self)
    }

    var isEmpty: Bool {
        expenses.isEmpty && subscriptions.isEmpty && budgets.isEmpty && settings.isEmpty
    }

    private var hasOnlyReadableRecords: Bool {
        expenses.allSatisfy { isReadable($0.amountMinorUnits, $0.currencyCode) }
            && subscriptions.allSatisfy { isReadable($0) }
            && budgets.allSatisfy { isReadable($0) }
    }

    private func isReadable(_ subscription: DeletedSubscription) -> Bool {
        isReadable(subscription.amountMinorUnits, subscription.currencyCode)
            && BillingCycle(rawValue: subscription.billingCycleCode) != nil
            && subscription.pastTerms.allSatisfy {
                isReadable($0.amountMinorUnits, $0.currencyCode)
                    && BillingCycle(rawValue: $0.billingCycleCode) != nil
            }
    }

    private func isReadable(_ budget: KeptBudget) -> Bool {
        isReadable(budget.limitMinorUnits, budget.currencyCode)
            && BudgetScope(code: budget.categoryCode) != nil
            && budget.pastLimits.allSatisfy { isReadable($0.limitMinorUnits, $0.currencyCode) }
    }

    private func isReadable(_ amount: Int, _ currencyCode: String) -> Bool {
        (0...AmountParser.largestMinorUnits).contains(amount) && Currency(rawValue: currencyCode) != nil
    }
}
