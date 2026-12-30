import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class StoreMigrationTests: XCTestCase {
    private var directory: URL!
    private var storeURL: URL { directory.appending(path: "budget.store") }
    private let expenseIdentifier = UUID()
    private let subscriptionIdentifier = UUID()
    private let startedAt = Date(timeIntervalSince1970: 1_766_600_000)
    private let nextRenewalAt = Date(timeIntervalSince1970: 1_798_136_000)

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    func testVersionedFirstStoreKeepsRecords() throws {
        try writeFirstStore(schema: Schema(versionedSchema: AppSchemaV1.self))
        try assertMigratedStoreKeepsRecords()
    }

    func testUnversionedFirstStoreKeepsRecords() throws {
        try writeFirstStore(schema: Schema(AppSchemaV1.models))
        try assertMigratedStoreKeepsRecords()
    }

    func testVersionedSecondStoreKeepsRecordsAndBudgets() throws {
        try writeSecondStore(schema: Schema(versionedSchema: AppSchemaV2.self))
        try assertMigratedStoreKeepsBudget()
    }

    func testUnversionedSecondStoreKeepsRecordsAndBudgets() throws {
        try writeSecondStore(schema: Schema(AppSchemaV2.models))
        try assertMigratedStoreKeepsBudget()
    }

    func testThirdStoreKeepsPauseDate() throws {
        for schema in [Schema(versionedSchema: AppSchemaV3.self), Schema(AppSchemaV3.models)] {
            let url = directory.appending(path: "\(UUID().uuidString).store")
            try autoreleasepool {
                let container = try ModelContainer(
                    for: schema,
                    configurations: ModelConfiguration(url: url)
                )
                let subscription = AppSchemaV3.RecurringSubscription(
                    id: subscriptionIdentifier,
                    name: "Cloud",
                    amountMinorUnits: 9_999,
                    startedAt: startedAt,
                    nextRenewalAt: nextRenewalAt
                )
                subscription.isActive = false
                subscription.pausedAt = nextRenewalAt
                container.mainContext.insert(subscription)
                try container.mainContext.save()
            }
            let container = try AppStore.open(at: url)
            let subscriptions = try container.mainContext.fetch(FetchDescriptor<RecurringSubscription>())
            XCTAssertEqual(subscriptions.map(\.id), [subscriptionIdentifier])
            XCTAssertEqual(subscriptions.first?.pausedAt, nextRenewalAt)
            XCTAssertEqual(subscriptions.first?.pauses, [])
        }
    }

    func testFourthStoreKeepsPausesAndCurrentPriceForHistory() throws {
        let pauses = [PausePeriod(pausedAt: startedAt, resumedAt: nextRenewalAt)]
        for schema in [Schema(versionedSchema: AppSchemaV4.self), Schema(AppSchemaV4.models)] {
            let url = directory.appending(path: "\(UUID().uuidString).store")
            try autoreleasepool {
                let container = try ModelContainer(
                    for: schema,
                    configurations: ModelConfiguration(url: url)
                )
                let subscription = AppSchemaV4.RecurringSubscription(
                    id: subscriptionIdentifier,
                    name: "Cloud",
                    amountMinorUnits: 9_999,
                    startedAt: startedAt,
                    nextRenewalAt: nextRenewalAt
                )
                subscription.pauses = pauses
                container.mainContext.insert(subscription)
                try container.mainContext.save()
            }
            let container = try AppStore.open(at: url)
            let subscriptions = try container.mainContext.fetch(FetchDescriptor<RecurringSubscription>())
            let subscription = try XCTUnwrap(subscriptions.first)
            XCTAssertEqual(subscriptions.map(\.id), [subscriptionIdentifier])
            XCTAssertEqual(subscription.pauses, pauses)
            XCTAssertEqual(subscription.pastTerms, [])
            let payment = try subscription.planned(in: Calendar(identifier: .gregorian))
                .payment(inMonthOf: startedAt, calendar: Calendar(identifier: .gregorian))
            XCTAssertEqual(payment?.money, Money(minorUnits: 9_999, currency: .krw))
        }
    }

    func testFifthStoreKeepsPastTermsAndCurrentCategoryForHistory() throws {
        let calendar = Calendar(identifier: .gregorian)
        let pastTerms = [
            PastTerms(
                amountMinorUnits: 5_000,
                currencyCode: "KRW",
                billingCycleCode: "monthly",
                nextRenewalAt: nextRenewalAt,
                endsBeforeMonth: MonthIndex.of(nextRenewalAt, calendar: calendar)
            )
        ]
        for schema in [Schema(versionedSchema: AppSchemaV5.self), Schema(AppSchemaV5.models)] {
            let url = directory.appending(path: "\(UUID().uuidString).store")
            try autoreleasepool {
                let container = try ModelContainer(
                    for: schema,
                    configurations: ModelConfiguration(url: url)
                )
                let subscription = AppSchemaV5.RecurringSubscription(
                    id: subscriptionIdentifier,
                    name: "Cloud",
                    amountMinorUnits: 9_999,
                    startedAt: startedAt,
                    nextRenewalAt: nextRenewalAt
                )
                subscription.categoryCode = "productivity"
                subscription.pastTerms = pastTerms
                container.mainContext.insert(subscription)
                try container.mainContext.save()
            }
            let container = try AppStore.open(at: url)
            let subscriptions = try container.mainContext.fetch(FetchDescriptor<RecurringSubscription>())
            let subscription = try XCTUnwrap(subscriptions.first)
            XCTAssertEqual(subscriptions.map(\.id), [subscriptionIdentifier])
            XCTAssertEqual(subscription.pastTerms, pastTerms)
            XCTAssertEqual(subscription.pastCategories, [])
            let payment = try subscription.planned(in: calendar).payment(inMonthOf: startedAt, calendar: calendar)
            XCTAssertEqual(payment?.money, Money(minorUnits: 5_000, currency: .krw))
            XCTAssertEqual(payment?.category, .productivity)
        }
    }

    func testSixthStoreKeepsHistoriesAndCurrentLimitForPastMonths() throws {
        let calendar = Calendar(identifier: .gregorian)
        let pastCategories = [
            PastCategory(
                categoryCode: "food",
                endsBeforeMonth: MonthIndex.of(nextRenewalAt, calendar: calendar)
            )
        ]
        let limit = BudgetLimit(category: .food, limit: Money(minorUnits: 70_000, currency: .krw))
        for schema in [Schema(versionedSchema: AppSchemaV6.self), Schema(AppSchemaV6.models)] {
            let url = directory.appending(path: "\(UUID().uuidString).store")
            try autoreleasepool {
                let container = try ModelContainer(
                    for: schema,
                    configurations: ModelConfiguration(url: url)
                )
                let subscription = AppSchemaV6.RecurringSubscription(
                    id: subscriptionIdentifier,
                    name: "Cloud",
                    amountMinorUnits: 9_999,
                    startedAt: startedAt,
                    nextRenewalAt: nextRenewalAt
                )
                subscription.pastCategories = pastCategories
                container.mainContext.insert(subscription)
                container.mainContext.insert(
                    AppSchemaV2.CategoryBudget(categoryCode: "food", limitMinorUnits: 70_000)
                )
                try container.mainContext.save()
            }
            let container = try AppStore.open(at: url)
            let subscriptions = try container.mainContext.fetch(FetchDescriptor<RecurringSubscription>())
            XCTAssertEqual(subscriptions.map(\.id), [subscriptionIdentifier])
            XCTAssertEqual(subscriptions.first?.pastCategories, pastCategories)
            let budgets = try container.mainContext.fetch(FetchDescriptor<CategoryBudget>())
            let budget = try XCTUnwrap(budgets.first)
            XCTAssertEqual(budgets.count, 1)
            XCTAssertEqual(budget.pastLimits, [])
            XCTAssertEqual(try budget.limit(), limit)
            XCTAssertEqual(try budget.limit(inMonthOf: startedAt, calendar: calendar), limit)
            try BudgetStore(context: container.mainContext).setLimit(
                Money(minorUnits: 90_000, currency: .krw),
                for: .food,
                at: nextRenewalAt,
                calendar: calendar
            )
            XCTAssertEqual(try budget.limit(inMonthOf: startedAt, calendar: calendar), limit)
        }
    }

    func testSeventhStoreReadsDaysInTheZoneOfTheFirstOpening() throws {
        let seoul = try calendar("Asia/Seoul")
        let losAngeles = try calendar("America/Los_Angeles")
        let firstOfNovember = DateComponents(year: 2026, month: 11, day: 1)
        let spentAt = try XCTUnwrap(seoul.date(from: firstOfNovember))
        let pastLimits = [
            PastLimit(hasLimit: true, limitMinorUnits: 50_000, currencyCode: "KRW", endsBeforeMonth: 24_322)
        ]
        for schema in [Schema(versionedSchema: AppSchemaV7.self), Schema(AppSchemaV7.models)] {
            let url = directory.appending(path: "\(UUID().uuidString).store")
            try autoreleasepool {
                let container = try ModelContainer(
                    for: schema,
                    configurations: ModelConfiguration(url: url)
                )
                let budget = AppSchemaV7.CategoryBudget(categoryCode: "food", limitMinorUnits: 70_000)
                budget.pastLimits = pastLimits
                container.mainContext.insert(budget)
                container.mainContext.insert(
                    AppSchemaV1.Expense(
                        id: expenseIdentifier,
                        title: "점심",
                        amountMinorUnits: 12_000,
                        spentAt: spentAt
                    )
                )
                container.mainContext.insert(
                    AppSchemaV6.RecurringSubscription(
                        id: subscriptionIdentifier,
                        name: "Cloud",
                        amountMinorUnits: 9_999,
                        startedAt: spentAt,
                        nextRenewalAt: spentAt
                    )
                )
                try container.mainContext.save()
            }
            for zone in [seoul.timeZone, losAngeles.timeZone] {
                try autoreleasepool {
                    let container = try AppStore.open(at: url, timeZone: zone)
                    let expense = try XCTUnwrap(
                        container.mainContext.fetch(FetchDescriptor<Expense>()).first
                    )
                    let subscription = try XCTUnwrap(
                        container.mainContext.fetch(FetchDescriptor<RecurringSubscription>()).first
                    )
                    let budget = try XCTUnwrap(
                        container.mainContext.fetch(FetchDescriptor<CategoryBudget>()).first
                    )
                    XCTAssertEqual(expense.id, expenseIdentifier)
                    XCTAssertEqual(expense.spentAt, spentAt)
                    XCTAssertEqual(subscription.id, subscriptionIdentifier)
                    XCTAssertEqual(budget.pastLimits, pastLimits)
                    for calendar in [seoul, losAngeles] {
                        let expected = try XCTUnwrap(calendar.date(from: firstOfNovember))
                        XCTAssertEqual(expense.spentDate(in: calendar), expected)
                        XCTAssertEqual(subscription.startDate(in: calendar), expected)
                        XCTAssertEqual(subscription.renewalDate(in: calendar), expected)
                    }
                }
            }
        }
    }

    func testEighthStoreKeepsZonesAndHasNoReminders() throws {
        for schema in [Schema(versionedSchema: AppSchemaV8.self), Schema(AppSchemaV8.models)] {
            let url = directory.appending(path: "\(UUID().uuidString).store")
            try autoreleasepool {
                let container = try ModelContainer(
                    for: schema,
                    configurations: ModelConfiguration(url: url)
                )
                let subscription = AppSchemaV8.RecurringSubscription(
                    id: subscriptionIdentifier,
                    name: "Cloud",
                    amountMinorUnits: 9_999,
                    startedAt: startedAt,
                    nextRenewalAt: nextRenewalAt
                )
                subscription.timeZoneIdentifier = "Asia/Seoul"
                let expense = AppSchemaV8.Expense(
                    id: expenseIdentifier, title: "점심", amountMinorUnits: 12_000, spentAt: startedAt
                )
                expense.timeZoneIdentifier = "America/Los_Angeles"
                container.mainContext.insert(subscription)
                container.mainContext.insert(expense)
                try container.mainContext.save()
            }
            let container = try AppStore.open(at: url)
            let subscriptions = try container.mainContext.fetch(FetchDescriptor<RecurringSubscription>())
            XCTAssertEqual(subscriptions.map(\.id), [subscriptionIdentifier])
            XCTAssertEqual(subscriptions.first?.timeZoneIdentifier, "Asia/Seoul")
            XCTAssertNil(try XCTUnwrap(subscriptions.first).reminder)
            let expenses = try container.mainContext.fetch(FetchDescriptor<Expense>())
            XCTAssertEqual(expenses.map(\.id), [expenseIdentifier])
            XCTAssertEqual(expenses.first?.timeZoneIdentifier, "America/Los_Angeles")
        }
    }

    func testNinthStoreKeepsRemindersAndHasNoNotes() throws {
        let pastLimits = [
            PastLimit(hasLimit: true, limitMinorUnits: 70_000, currencyCode: "KRW", endsBeforeMonth: 24_323)
        ]
        for schema in [Schema(versionedSchema: AppSchemaV9.self), Schema(AppSchemaV9.models)] {
            let url = directory.appending(path: "\(UUID().uuidString).store")
            try autoreleasepool {
                let container = try ModelContainer(
                    for: schema,
                    configurations: ModelConfiguration(url: url)
                )
                let subscription = AppSchemaV9.RecurringSubscription(
                    id: subscriptionIdentifier,
                    name: "Cloud",
                    amountMinorUnits: 9_999,
                    startedAt: startedAt,
                    nextRenewalAt: nextRenewalAt
                )
                subscription.reminderDaysBefore = 3
                let expense = AppSchemaV8.Expense(
                    id: expenseIdentifier, title: "점심", amountMinorUnits: 12_000, spentAt: startedAt
                )
                expense.note = "회사 근처"
                let budget = AppSchemaV7.CategoryBudget(categoryCode: "food", limitMinorUnits: 90_000)
                budget.pastLimits = pastLimits
                container.mainContext.insert(subscription)
                container.mainContext.insert(expense)
                container.mainContext.insert(budget)
                try container.mainContext.save()
            }
            let container = try AppStore.open(at: url)
            let subscription = try XCTUnwrap(
                container.mainContext.fetch(FetchDescriptor<RecurringSubscription>()).first
            )
            XCTAssertEqual(subscription.id, subscriptionIdentifier)
            XCTAssertEqual(subscription.reminder, .threeDaysBefore)
            XCTAssertEqual(subscription.note, "")
            let expense = try XCTUnwrap(container.mainContext.fetch(FetchDescriptor<Expense>()).first)
            XCTAssertEqual(expense.id, expenseIdentifier)
            XCTAssertEqual(expense.note, "회사 근처")
            let budget = try XCTUnwrap(container.mainContext.fetch(FetchDescriptor<CategoryBudget>()).first)
            XCTAssertEqual(budget.limitMinorUnits, 90_000)
            XCTAssertEqual(budget.pastLimits, pastLimits)
        }
    }

    func testTenthStoreKeepsNotesAndHasNoReceipts() throws {
        for schema in [Schema(versionedSchema: AppSchemaV10.self), Schema(AppSchemaV10.models)] {
            let url = directory.appending(path: "\(UUID().uuidString).store")
            try autoreleasepool {
                let container = try ModelContainer(
                    for: schema,
                    configurations: ModelConfiguration(url: url)
                )
                let subscription = RecurringSubscription(
                    id: subscriptionIdentifier,
                    name: "Cloud",
                    money: Money(minorUnits: 9_999, currency: .krw),
                    billingCycle: .monthly,
                    startedAt: startedAt,
                    nextRenewalAt: nextRenewalAt
                )
                subscription.note = "가족과 함께"
                let expense = AppSchemaV8.Expense(
                    id: expenseIdentifier, title: "점심", amountMinorUnits: 12_000, spentAt: startedAt
                )
                expense.note = "회사 근처"
                container.mainContext.insert(subscription)
                container.mainContext.insert(expense)
                try container.mainContext.save()
            }
            let receipt = Data(repeating: 7, count: 300_000)
            try autoreleasepool {
                let container = try AppStore.open(at: url)
                let expense = try XCTUnwrap(container.mainContext.fetch(FetchDescriptor<Expense>()).first)
                XCTAssertEqual(expense.id, expenseIdentifier)
                XCTAssertEqual(expense.note, "회사 근처")
                XCTAssertNil(expense.receipt)
                let subscription = try XCTUnwrap(
                    container.mainContext.fetch(FetchDescriptor<RecurringSubscription>()).first
                )
                XCTAssertEqual(subscription.note, "가족과 함께")
                expense.receipt = receipt
                try container.mainContext.save()
            }
            let container = try AppStore.open(at: url)
            let expense = try XCTUnwrap(container.mainContext.fetch(FetchDescriptor<Expense>()).first)
            XCTAssertEqual(expense.receipt, receipt)
        }
    }

    func testUnreadableStoreThrowsAndIsLeftUntouched() throws {
        let contents = Data("not a database".utf8)
        try contents.write(to: storeURL)
        XCTAssertThrowsError(try AppStore.open(at: storeURL))
        XCTAssertEqual(try Data(contentsOf: storeURL), contents)
    }

    private func calendar(_ identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: identifier))
        return calendar
    }

    private func writeFirstStore(schema: Schema) throws {
        try writeStore(schema: schema) { _ in }
    }

    private func writeSecondStore(schema: Schema) throws {
        try writeStore(schema: schema) { context in
            context.insert(AppSchemaV2.CategoryBudget(categoryCode: "food", limitMinorUnits: 70_000))
        }
    }

    private func writeStore(schema: Schema, addingTo extra: (ModelContext) -> Void) throws {
        try autoreleasepool {
            let container = try ModelContainer(
                for: schema,
                configurations: ModelConfiguration(url: storeURL)
            )
            let context = container.mainContext
            extra(context)
            context.insert(
                AppSchemaV1.Expense(
                    id: expenseIdentifier,
                    title: "점심",
                    amountMinorUnits: 12_000,
                    spentAt: startedAt
                )
            )
            let subscription = AppSchemaV1.RecurringSubscription(
                id: subscriptionIdentifier,
                name: "Cloud",
                amountMinorUnits: 9_999,
                startedAt: startedAt,
                nextRenewalAt: nextRenewalAt
            )
            subscription.currencyCode = "USD"
            subscription.billingCycleCode = "yearly"
            subscription.categoryCode = "productivity"
            subscription.isActive = false
            context.insert(subscription)
            try context.save()
        }
    }

    private func assertMigratedStoreKeepsRecords() throws {
        try autoreleasepool {
            let container = try AppStore.open(at: storeURL)
            try assertRecords(in: container.mainContext)
            try BudgetStore(context: container.mainContext)
                .setLimit(Money(minorUnits: 50_000, currency: .krw), for: .food)
        }
        let reopened = try AppStore.open(at: storeURL)
        try assertRecords(in: reopened.mainContext)
        XCTAssertEqual(try reopened.mainContext.fetchCount(FetchDescriptor<CategoryBudget>()), 1)
    }

    private func assertMigratedStoreKeepsBudget() throws {
        let container = try AppStore.open(at: storeURL)
        try assertRecords(in: container.mainContext)
        let budgets = try container.mainContext.fetch(FetchDescriptor<CategoryBudget>())
        XCTAssertEqual(
            try budgets.map { try $0.limit() },
            [BudgetLimit(category: .food, limit: Money(minorUnits: 70_000, currency: .krw))]
        )
    }

    private func assertRecords(in context: ModelContext) throws {
        let expenses = try context.fetch(FetchDescriptor<Expense>())
        XCTAssertEqual(expenses.count, 1)
        let expense = try XCTUnwrap(expenses.first)
        XCTAssertEqual(expense.id, expenseIdentifier)
        XCTAssertEqual(expense.title, "점심")
        XCTAssertEqual(try expense.money(), Money(minorUnits: 12_000, currency: .krw))
        XCTAssertEqual(expense.spentAt, startedAt)

        let subscriptions = try context.fetch(FetchDescriptor<RecurringSubscription>())
        XCTAssertEqual(subscriptions.count, 1)
        let subscription = try XCTUnwrap(subscriptions.first)
        XCTAssertEqual(subscription.id, subscriptionIdentifier)
        XCTAssertEqual(subscription.name, "Cloud")
        XCTAssertEqual(
            try subscription.charge(),
            RecurringCharge(money: Money(minorUnits: 9_999, currency: .usd), cycle: .yearly)
        )
        XCTAssertEqual(subscription.startedAt, startedAt)
        XCTAssertEqual(subscription.nextRenewalAt, nextRenewalAt)
        XCTAssertEqual(subscription.category, .productivity)
        XCTAssertFalse(subscription.isActive)
        XCTAssertNil(subscription.pausedAt)
        XCTAssertFalse(subscription.hasPayments)
    }
}
