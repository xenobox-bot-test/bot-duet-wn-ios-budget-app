import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class BackupTests: XCTestCase {
    private let suites = [UUID().uuidString, UUID().uuidString]
    private let day = Date(timeIntervalSince1970: 1_798_182_000.25)
    private var containers: [ModelContainer] = []

    override func tearDown() async throws {
        suites.forEach { UserDefaults.standard.removePersistentDomain(forName: $0) }
    }

    func testEverythingComesBackOnANewPhone() throws {
        let old = try store(suites[0])
        try fill(old)
        let backup = try old.backup()
        XCTAssertEqual(backup.expenses.count, 2)
        XCTAssertEqual(backup.expenses.last?.receipt, Data([1, 2, 3]))

        let new = try store(suites[1])
        let restored = try new.restore(Backup(reading: backup.data()))
        XCTAssertEqual(restored, backup)
        XCTAssertEqual(restored.contents, "지출 2건, 구독 1개, 예산 1개, 수입과 환율 설정")
        XCTAssertEqual(try new.backup(), backup)
        XCTAssertTrue(try new.missing(from: backup).isEmpty)
        XCTAssertTrue(try new.restore(backup).isEmpty)
        XCTAssertEqual(try new.backup(), backup)
    }

    func testRecordsInTheAppAreKeptAsTheyAre() throws {
        let store = try store(suites[0])
        try fill(store)
        let backup = try store.backup()

        let expenses = try store.context.fetch(FetchDescriptor<Expense>(sortBy: [SortDescriptor(\.spentAt)]))
        let lunch = try XCTUnwrap(expenses.first)
        lunch.title = "저녁"
        store.context.delete(try XCTUnwrap(expenses.last))
        let budget = try XCTUnwrap(try store.context.fetch(FetchDescriptor<CategoryBudget>()).first)
        budget.limitMinorUnits = 700_000
        try store.context.save()
        store.defaults.set("USD=150000", forKey: WonRates.key)
        store.defaults.removeObject(forKey: MonthlyIncome.key)

        let missing = try store.restore(backup)
        XCTAssertEqual(missing.expenses.map(\.title), ["책"])
        XCTAssertTrue(missing.subscriptions.isEmpty)
        XCTAssertTrue(missing.budgets.isEmpty)
        XCTAssertEqual(missing.settings, [MonthlyIncome.key: "24322=3000000"])

        let after = try store.backup()
        XCTAssertEqual(after.expenses.map(\.title), ["저녁", "책"])
        XCTAssertEqual(after.budgets.map(\.limitMinorUnits), [700_000])
        XCTAssertEqual(after.settings[WonRates.key], "USD=150000")
        XCTAssertEqual(after.settings[MonthlyIncome.key], "24322=3000000")
    }

    func testARecordWrittenTwiceInTheFileIsAddedOnce() throws {
        let old = try store(suites[0])
        try fill(old)
        let backup = try old.backup()
        let doubled = Backup(
            expenses: backup.expenses + backup.expenses,
            subscriptions: backup.subscriptions + backup.subscriptions,
            budgets: backup.budgets + backup.budgets,
            settings: ["appLockEnabled": "1"]
        )
        let new = try store(suites[1])
        let restored = try new.restore(doubled)
        XCTAssertEqual(restored.expenses, backup.expenses)
        XCTAssertEqual(restored.subscriptions, backup.subscriptions)
        XCTAssertEqual(restored.budgets, backup.budgets)
        XCTAssertTrue(restored.settings.isEmpty)
        XCTAssertNil(new.defaults.string(forKey: "appLockEnabled"))
    }

    func testOtherFilesAreRefusedWithAReason() throws {
        let store = try store(suites[0])
        try fill(store)
        let text = try XCTUnwrap(String(data: store.backup().data(), encoding: .utf8))
        let cases: [(String, BackupError)] = [
            ("", .notABackup),
            ("date,title\n", .notABackup),
            (#"{"format":"other","version":1}"#, .notABackup),
            (#"{"format":"subscription-budget-backup","version":2}"#, .fromANewerApp),
            (#"{"format":"subscription-budget-backup","version":1}"#, .damaged),
            (text.replacingOccurrences(of: "\"KRW\"", with: "\"XXX\""), .damaged),
            (text.replacingOccurrences(of: "9000", with: "-9000"), .damaged),
            (text.replacingOccurrences(of: "\"yearly\"", with: "\"daily\""), .damaged),
            (String(text.dropLast(5)), .notABackup)
        ]
        for (text, reason) in cases {
            XCTAssertThrowsError(try Backup(reading: Data(text.utf8)), text) { error in
                XCTAssertEqual(error as? BackupError, reason, text)
            }
        }
    }

    func testTheFileIsNamedAfterItsDayAndCanBeRead() async throws {
        let container = try AppStore.openInMemory()
        try fill(BackupStore(context: container.mainContext, defaults: defaults(suites[0])))
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        let seoul = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        let newYear = try XCTUnwrap(
            Calendar(identifier: .gregorian).date(
                from: DateComponents(timeZone: .gmt, year: 2026, month: 12, day: 31, hour: 15)
            )
        )
        let url = try await BackupFile(container: container, timeZone: seoul).write(on: newYear, in: folder)
        XCTAssertEqual(url.lastPathComponent, "가계부 백업 2027-01-01.json")
        let backup = try await Backup.read(url)
        XCTAssertEqual(backup.expenses.map(\.title), ["점심", "책"])
    }

    private func store(_ suite: String) throws -> BackupStore {
        let container = try AppStore.openInMemory()
        containers.append(container)
        return BackupStore(context: container.mainContext, defaults: try defaults(suite))
    }

    private func defaults(_ suite: String) throws -> UserDefaults {
        try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    private func fill(_ store: BackupStore) throws {
        let lunch = Expense(
            title: "점심",
            money: Money(minorUnits: 9_000, currency: .krw),
            spentAt: day,
            category: .food,
            note: "#회사 \"김밥\"",
            timeZone: try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        )
        let book = Expense(
            title: "책",
            money: Money(minorUnits: 1_250, currency: .usd),
            spentAt: day.addingTimeInterval(86_400),
            timeZone: try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        )
        book.receipt = Data([1, 2, 3])
        let video = RecurringSubscription(
            name: "Video",
            money: Money(minorUnits: 17_000, currency: .krw),
            billingCycle: .yearly,
            startedAt: day,
            nextRenewalAt: day.addingTimeInterval(86_400),
            category: .entertainment,
            isActive: false,
            pausedAt: day.addingTimeInterval(172_800),
            reminder: .oneDayBefore,
            note: "#가족"
        )
        video.pauses = [PausePeriod(pausedAt: day, resumedAt: day.addingTimeInterval(3_600))]
        video.pastTerms = [
            PastTerms(
                amountMinorUnits: 799,
                currencyCode: "USD",
                billingCycleCode: "monthly",
                nextRenewalAt: day,
                endsBeforeMonth: 24_322
            )
        ]
        video.pastCategories = [PastCategory(categoryCode: "other", endsBeforeMonth: 24_322)]
        let food = CategoryBudget(category: .food, limit: Money(minorUnits: 500_000, currency: .krw))
        food.pastLimits = [
            PastLimit(hasLimit: true, limitMinorUnits: 300_000, currencyCode: "KRW", endsBeforeMonth: 24_322)
        ]
        store.context.insert(lunch)
        store.context.insert(book)
        store.context.insert(video)
        store.context.insert(food)
        try store.context.save()
        store.defaults.set("24322=3000000", forKey: MonthlyIncome.key)
        store.defaults.set("USD=138000", forKey: WonRates.key)
    }
}
