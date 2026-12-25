import SwiftData
@testable import SubscriptionBudget

enum TestContainer {
    static func make() throws -> ModelContainer {
        try ModelContainer(
            for: Schema(AppSchema.models),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }
}
