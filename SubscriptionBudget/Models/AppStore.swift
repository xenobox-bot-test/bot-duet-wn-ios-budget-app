import Foundation
import SwiftData

enum AppStore {
    static let shared = Result { try open() }

    static func open() throws -> ModelContainer {
        #if DEBUG
        if let name = ProcessInfo.processInfo.environment["UITEST_STORE"] {
            let container = try open(at: .temporaryDirectory.appending(path: name))
            try UITestSeed.apply(to: container)
            return container
        }
        #endif
        return try open(ModelConfiguration())
    }

    static func open(at url: URL, timeZone: TimeZone = .current) throws -> ModelContainer {
        try open(ModelConfiguration(url: url), timeZone: timeZone)
    }

    static func openInMemory() throws -> ModelContainer {
        try open(ModelConfiguration(isStoredInMemoryOnly: true))
    }

    private static func open(
        _ configuration: ModelConfiguration,
        timeZone: TimeZone = .current
    ) throws -> ModelContainer {
        let container = try ModelContainer(
            for: Schema(versionedSchema: AppSchemaLatest.self),
            migrationPlan: AppMigrationPlan.self,
            configurations: configuration
        )
        try? recordTimeZone(timeZone, in: ModelContext(container))
        return container
    }

    private static func recordTimeZone(_ timeZone: TimeZone, in context: ModelContext) throws {
        let expenses = try context.fetch(
            FetchDescriptor<Expense>(predicate: #Predicate { $0.timeZoneIdentifier == nil })
        )
        let subscriptions = try context.fetch(
            FetchDescriptor<RecurringSubscription>(predicate: #Predicate { $0.timeZoneIdentifier == nil })
        )
        guard !expenses.isEmpty || !subscriptions.isEmpty else { return }
        expenses.forEach { $0.timeZoneIdentifier = timeZone.identifier }
        subscriptions.forEach { $0.timeZoneIdentifier = timeZone.identifier }
        try context.save()
    }
}
