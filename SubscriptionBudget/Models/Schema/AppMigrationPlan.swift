import SwiftData

typealias AppSchemaLatest = AppSchemaV11

enum AppMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [
            AppSchemaV1.self,
            AppSchemaV2.self,
            AppSchemaV3.self,
            AppSchemaV4.self,
            AppSchemaV5.self,
            AppSchemaV6.self,
            AppSchemaV7.self,
            AppSchemaV8.self,
            AppSchemaV9.self,
            AppSchemaV10.self,
            AppSchemaV11.self
        ]
    }

    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: AppSchemaV1.self, toVersion: AppSchemaV2.self),
            .lightweight(fromVersion: AppSchemaV2.self, toVersion: AppSchemaV3.self),
            .lightweight(fromVersion: AppSchemaV3.self, toVersion: AppSchemaV4.self),
            .lightweight(fromVersion: AppSchemaV4.self, toVersion: AppSchemaV5.self),
            .lightweight(fromVersion: AppSchemaV5.self, toVersion: AppSchemaV6.self),
            .lightweight(fromVersion: AppSchemaV6.self, toVersion: AppSchemaV7.self),
            .lightweight(fromVersion: AppSchemaV7.self, toVersion: AppSchemaV8.self),
            .lightweight(fromVersion: AppSchemaV8.self, toVersion: AppSchemaV9.self),
            .lightweight(fromVersion: AppSchemaV9.self, toVersion: AppSchemaV10.self),
            .lightweight(fromVersion: AppSchemaV10.self, toVersion: AppSchemaV11.self)
        ]
    }
}
