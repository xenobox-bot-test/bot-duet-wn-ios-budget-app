import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class BudgetStoreTests: XCTestCase {
    private var verificationContext: ModelContext?

    func testSettingLimitTwiceKeepsOneBudget() throws {
        let container = try AppStore.openInMemory()
        let store = BudgetStore(context: container.mainContext)
        try store.setLimit(Money(minorUnits: 100_000, currency: .krw), for: .food)
        try store.setLimit(Money(minorUnits: 25_000, currency: .usd), for: .food)

        XCTAssertEqual(
            try fetch(container).map { try $0.limit() },
            [BudgetLimit(category: .food, limit: Money(minorUnits: 25_000, currency: .usd))]
        )
    }

    func testRemovingLimitLeavesOtherCategories() throws {
        let container = try AppStore.openInMemory()
        let store = BudgetStore(context: container.mainContext)
        try store.setLimit(Money(minorUnits: 100_000, currency: .krw), for: .food)
        try store.setLimit(Money(minorUnits: 50_000, currency: .krw), for: .health)
        try store.removeLimit(for: .food)
        try store.removeLimit(for: .housing)

        XCTAssertEqual(try fetch(container).map(\.categoryCode), ["health"])
    }

    func testUnsupportedStoredCategoryThrows() throws {
        let container = try AppStore.openInMemory()
        let budget = CategoryBudget(category: .food, limit: .zero(.krw))
        container.mainContext.insert(budget)
        budget.categoryCode = "travel"
        XCTAssertThrowsError(try budget.limit()) { error in
            XCTAssertEqual(error as? ModelValueError, .unsupportedCategory("travel"))
        }
    }

    private func fetch(_ container: ModelContainer) throws -> [CategoryBudget] {
        let context = ModelContext(container)
        verificationContext = context
        return try context.fetch(FetchDescriptor<CategoryBudget>())
    }
}
