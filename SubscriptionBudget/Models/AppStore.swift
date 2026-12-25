import Foundation
import SwiftData

enum AppStore {
    static func open() throws -> ModelContainer {
        try open(ModelConfiguration())
    }

    static func open(at url: URL) throws -> ModelContainer {
        try open(ModelConfiguration(url: url))
    }

    static func openInMemory() throws -> ModelContainer {
        try open(ModelConfiguration(isStoredInMemoryOnly: true))
    }

    private static func open(_ configuration: ModelConfiguration) throws -> ModelContainer {
        try ModelContainer(
            for: Schema(versionedSchema: AppSchemaV2.self),
            migrationPlan: AppMigrationPlan.self,
            configurations: configuration
        )
    }
}
