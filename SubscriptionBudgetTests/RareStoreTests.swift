import SwiftData
import XCTest
@testable import SubscriptionBudget

private enum FutureSchema: VersionedSchema {
    static let versionIdentifier = Schema.Version(99, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Expense.self]
    }

    @Model
    final class Expense {
        @Attribute(.unique) var id: UUID = UUID()
        var title: String = ""
        var receipt: String = ""

        init(title: String, receipt: String) {
            self.title = title
            self.receipt = receipt
        }
    }
}

@MainActor
final class RareStoreTests: XCTestCase {
    private var directory: URL!
    private var storeURL: URL { directory.appending(path: "budget.store") }

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    func testFailedSavesLeaveEveryRecordAsItWas() throws {
        try writeRecords()
        let schema = Schema(versionedSchema: AppSchemaLatest.self)
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, url: storeURL, allowsSave: false)
        )
        let context = container.mainContext
        let subscription = try XCTUnwrap(
            context.fetch(FetchDescriptor<RecurringSubscription>()).first
        )
        let expense = try XCTUnwrap(context.fetch(FetchDescriptor<Expense>()).first)
        let store = SubscriptionStore(context: context)

        XCTAssertThrowsError(try store.update(subscription, with: values(name: "Radio", amount: 2_000)))
        XCTAssertEqual(subscription.name, "Music")
        XCTAssertEqual(subscription.amountMinorUnits, 1_000)
        XCTAssertTrue(subscription.pastTerms.isEmpty)
        XCTAssertThrowsError(try store.pause(subscription))
        XCTAssertTrue(subscription.isActive)
        XCTAssertThrowsError(try store.add(values(name: "Radio", amount: 2_000)))
        XCTAssertThrowsError(try store.delete([subscription]))
        XCTAssertThrowsError(try ExpenseStore(context: context).delete([expense]))
        XCTAssertThrowsError(
            try BudgetStore(context: context).setLimit(Money(minorUnits: 5, currency: .krw), for: .food)
        )

        XCTAssertFalse(context.hasChanges)
        XCTAssertEqual(
            try context.fetch(FetchDescriptor<RecurringSubscription>()).map(\.name), ["Music"]
        )
        XCTAssertEqual(try context.fetch(FetchDescriptor<Expense>()).map(\.title), ["Lunch"])
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<CategoryBudget>()), 0)
    }

    func testNewerStoreIsRefusedAndKept() throws {
        try autoreleasepool {
            let container = try ModelContainer(
                for: Schema(versionedSchema: FutureSchema.self),
                configurations: ModelConfiguration(url: storeURL)
            )
            container.mainContext.insert(FutureSchema.Expense(title: "Lunch", receipt: "A-1"))
            try container.mainContext.save()
        }

        XCTAssertThrowsError(try AppStore.open(at: storeURL))

        let container = try ModelContainer(
            for: Schema(versionedSchema: FutureSchema.self),
            configurations: ModelConfiguration(url: storeURL)
        )
        XCTAssertEqual(
            try container.mainContext.fetch(FetchDescriptor<FutureSchema.Expense>()).map(\.receipt),
            ["A-1"]
        )
    }

    func testCutOffStoreIsNotShownAsEmpty() throws {
        try writeRecords()
        let handle = try FileHandle(forWritingTo: storeURL)
        try handle.truncate(atOffset: 6_000)
        try handle.close()
        for suffix in ["-wal", "-shm"] {
            try? FileManager.default.removeItem(at: URL(filePath: storeURL.path() + suffix))
        }

        XCTAssertThrowsError(
            try AppStore.open(at: storeURL).mainContext.fetch(FetchDescriptor<Expense>())
        )
    }

    private func writeRecords() throws {
        try autoreleasepool {
            let container = try AppStore.open(at: storeURL)
            try SubscriptionStore(context: container.mainContext).add(values(name: "Music", amount: 1_000))
            try ExpenseStore(context: container.mainContext).add(
                ValidExpense(
                    title: "Lunch",
                    money: Money(minorUnits: 9_000, currency: .krw),
                    spentAt: .now,
                    category: .food,
                    note: ""
                )
            )
        }
    }

    private func values(name: String, amount: Int) -> ValidSubscription {
        ValidSubscription(
            name: name,
            money: Money(minorUnits: amount, currency: .krw),
            billingCycle: .monthly,
            startedAt: .now.addingTimeInterval(-86_400 * 90),
            nextRenewalAt: .now,
            category: .entertainment,
            isActive: true
        )
    }
}
