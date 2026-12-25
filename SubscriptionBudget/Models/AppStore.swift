import Foundation
import SwiftData

enum AppStore {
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

    static func open(at url: URL) throws -> ModelContainer {
        try open(ModelConfiguration(url: url))
    }

    static func openInMemory() throws -> ModelContainer {
        try open(ModelConfiguration(isStoredInMemoryOnly: true))
    }

    private static func open(_ configuration: ModelConfiguration) throws -> ModelContainer {
        try ModelContainer(
            for: Schema(versionedSchema: AppSchemaV5.self),
            migrationPlan: AppMigrationPlan.self,
            configurations: configuration
        )
    }
}
