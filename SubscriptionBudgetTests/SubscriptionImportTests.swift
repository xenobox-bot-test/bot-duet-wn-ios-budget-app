import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class SubscriptionImportTests: XCTestCase {
    private var calendar: Calendar!
    private var verificationContext: ModelContext?

    override func setUpWithError() throws {
        calendar = try calendar(in: "Asia/Seoul")
    }

    func testExportedSubscriptionsComeBackWithTheirHistory() throws {
        let source = try sourceWithHistory()
        let file = try importFile(exported(from: source))
        XCTAssertEqual(file.rejectedRows, [])
        XCTAssertTrue(file.hasDetails)

        let target = try AppStore.openInMemory()
        XCTAssertEqual(
            try SubscriptionStore(context: target.mainContext).addNewRows(in: file, calendar: calendar),
            3
        )
        XCTAssertEqual(try exported(from: target), try exported(from: source))
        for (year, month) in [(2025, 12), (2026, 2), (2026, 4), (2026, 6), (2026, 8), (2026, 12), (2027, 2)] {
            XCTAssertEqual(
                try payments(in: target, year, month),
                try payments(in: source, year, month),
                "\(year)-\(month)"
            )
        }
        XCTAssertEqual(try payments(in: target, 2026, 2), ["Cloud 9900 other 2", "Rent 500000 housing 28"])
        XCTAssertEqual(try payments(in: target, 2026, 6), ["Rent 500000 housing 30"])
        XCTAssertEqual(try payments(in: target, 2026, 12), ["Cloud 12000 productivity 2", "Rent 500000 housing 30"])
    }

    func testImportingAnOwnExportAgainAddsNothing() throws {
        let container = try sourceWithHistory()
        for zone in ["Asia/Seoul", "America/Los_Angeles", "Pacific/Kiritimati"] {
            calendar = try calendar(in: zone)
            let file = try importFile(exported(from: container, today: date(2027, 5, 1)))
            let plan = try SubscriptionStore(context: container.mainContext).plan(for: file, calendar: calendar)
            XCTAssertEqual(plan.unchangedCount, 3, zone)
            XCTAssertEqual(plan.newRows, [], zone)
        }
    }

    func testSubscriptionEditedAfterExportIsKeptAndShown() throws {
        let container = try sourceWithHistory()
        let store = SubscriptionStore(context: container.mainContext)
        let file = try importFile(exported(from: container))
        let cloud = try XCTUnwrap(try fetchInMain(container).first { $0.name == "Cloud" })
        var draft = try SubscriptionDraft(subscription: cloud, calendar: calendar, locale: posix)
        draft.amountText = "15000"
        try store.update(
            cloud,
            with: draft.validated(calendar: calendar, locale: posix),
            at: date(2026, 12, 25),
            calendar: calendar
        )

        let plan = try store.plan(for: file, calendar: calendar)
        XCTAssertEqual(plan.unchangedCount, 2)
        XCTAssertEqual(plan.conflicts.map(\.row.values.money.minorUnits), [12_000])
        XCTAssertEqual(plan.conflicts.map { $0.recorded?.money.minorUnits }, [15_000])
        XCTAssertEqual(try store.addNewRows(in: file, calendar: calendar), 0)
        XCTAssertEqual(cloud.amountMinorUnits, 15_000)
    }

    func testOldFilesAreReadAndReportWhatTheyLack() throws {
        let file = try importFile(
            oldHeader
                + "Music,entertainment,10900,KRW,monthly,2026-01-31,2027-01-31,true\r\n"
                + "Video,entertainment,17000,KRW,monthly,2026-01-05,2026-06-05,false\r\n"
        )
        XCTAssertEqual(file.missingColumns, Set(CSVExporter.subscriptionDetailColumns))
        let container = try AppStore.openInMemory()
        let store = SubscriptionStore(context: container.mainContext)
        XCTAssertEqual(try store.addNewRows(in: file, calendar: calendar), 2)
        XCTAssertEqual(try store.plan(for: file, calendar: calendar).unchangedCount, 2)
        XCTAssertEqual(try payments(in: container, 2026, 2), ["Music 10900 entertainment 28"])

        let raised = try importFile(oldHeader + "Music,entertainment,9900,KRW,monthly,2026-01-31,2026-08-31,true\r\n")
        let plan = try store.plan(for: raised, calendar: calendar)
        XCTAssertEqual(plan.newRows, [])
        XCTAssertEqual(plan.conflicts.map { $0.recorded?.money.minorUnits }, [10_900])
    }

    func testFileWithoutNotesDoesNotConflictWithARecordedNote() throws {
        let container = try AppStore.openInMemory()
        let store = SubscriptionStore(context: container.mainContext)
        let row = "Rent,housing,500000,KRW,monthly,2026-01-15,2027-01-15,true,2026-01-15,,,,,3,"
        let older = try importFile(newHeader + row + "\r\n")
        XCTAssertTrue(older.hasDetails)
        XCTAssertFalse(older.hasNotes)
        XCTAssertEqual(try store.addNewRows(in: older, calendar: calendar), 1)
        let rent = try XCTUnwrap(try fetchInMain(container).first)
        XCTAssertEqual(rent.reminder, .threeDaysBefore)
        rent.note = "집주인 계좌"
        XCTAssertEqual(try store.plan(for: older, calendar: calendar).unchangedCount, 1)

        let header = newHeader.replacingOccurrences(of: ",id\r\n", with: ",id,note\r\n")
        let changed = try importFile(header + row + ",관리비 포함\r\n")
        let plan = try store.plan(for: changed, calendar: calendar)
        XCTAssertEqual(plan.conflicts.map(\.row.values.note), ["관리비 포함"])
        XCTAssertEqual(plan.conflicts.map { $0.recorded?.note }, ["집주인 계좌"])
    }

    func testEditedNextRenewalWinsOverTheOldAnchor() throws {
        let row = "Rent,housing,500000,KRW,monthly,2026-01-15,%@,true,2026-01-30,,,,,,\r\n"
        let kept = try importFile(newHeader + String(format: row, "2027-02-28"))
        XCTAssertEqual(kept.rows.map(\.values.renewalAnchor).map(day), ["2026-01-30"])
        let edited = try importFile(newHeader + String(format: row, "2027-02-20"))
        XCTAssertEqual(edited.rows.map(\.values.renewalAnchor).map(day), ["2027-02-20"])
    }

    func testRemindersAreDroppedWithoutPermission() throws {
        let file = try importFile(exported(from: sourceWithHistory()))
        let container = try AppStore.openInMemory()
        try SubscriptionStore(context: container.mainContext)
            .addNewRows(in: file, keepingReminders: false, calendar: calendar)
        XCTAssertEqual(try fetch(container).compactMap(\.reminder), [])
    }

    func testRejectedRowsNameTheReason() throws {
        let valid = ["a", "other", "1", "KRW", "monthly", "2026-01-01", "2026-02-01", "true",
                     "", "", "", "", "", "", ""]
        func row(_ changes: [Int: String]) -> String {
            valid.indices.map { changes[$0] ?? valid[$0] }.joined(separator: ",") + "\r\n"
        }
        let cases: [([Int: String], ImportProblem)] = [
            ([0: " "], .emptyName),
            ([4: "weekly"], .unknownCycle("weekly")),
            ([7: "yes"], .unknownActivity("yes")),
            ([6: "2025-12-31"], .renewalBeforeStart),
            ([9: "2026-03-01"], .invalidDetail(column: "paused_at", "2026-03-01")),
            ([10: "2026-03-01"], .invalidDetail(column: "pauses", "2026-03-01")),
            ([10: "2026-04-01~2026-03-01"], .invalidDetail(column: "pauses", "2026-04-01~2026-03-01")),
            ([11: "<2026-13 1 KRW monthly 2026-01-01"],
             .invalidDetail(column: "past_terms", "<2026-13 1 KRW monthly 2026-01-01")),
            ([12: "<2026-05 food; <2026-03 other"],
             .invalidDetail(column: "past_categories", "<2026-05 food; <2026-03 other")),
            ([13: "2"], .invalidDetail(column: "reminder_days_before", "2"))
        ]
        let file = try importFile(newHeader + row([:]) + cases.map { row($0.0) }.joined())
        XCTAssertEqual(file.rows.map(\.id), [2])
        XCTAssertEqual(file.rejectedRows.map(\.problem), cases.map { $0.1 })
    }

    func testExpenseFileIsRefused() {
        XCTAssertThrowsError(try importFile("date,title,category,amount,currency,note,id\r\n")) { error in
            XCTAssertEqual(
                error as? ImportError,
                .missingColumns(["name", "cycle", "started_at", "next_renewal_at", "active"])
            )
        }
    }

    func testFailedSaveAddsNothing() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        let first = try AppStore.open(at: url)
        let readOnly = try ModelContainer(
            for: Schema(versionedSchema: AppSchemaLatest.self),
            configurations: ModelConfiguration(url: url, allowsSave: false)
        )
        let file = try importFile(exported(from: sourceWithHistory()))
        XCTAssertThrowsError(
            try SubscriptionStore(context: readOnly.mainContext).addNewRows(in: file, calendar: calendar)
        )
        XCTAssertFalse(readOnly.mainContext.hasChanges)
        XCTAssertEqual(try fetch(first).count, 0)
    }

    private let posix = Locale(identifier: "en_US_POSIX")
    private let oldHeader = "name,category,amount,currency,cycle,started_at,next_renewal_at,active\r\n"
    private let newHeader = "name,category,amount,currency,cycle,started_at,next_renewal_at,active,"
        + "renewal_anchor_at,paused_at,pauses,past_terms,past_categories,reminder_days_before,id\r\n"

    private func sourceWithHistory() throws -> ModelContainer {
        let container = try AppStore.openInMemory()
        let cloud = try subscription("Cloud", 12_000, start: date(2025, 11, 2), renewal: date(2026, 12, 2))
        cloud.categoryCode = SpendingCategory.productivity.rawValue
        cloud.reminderDaysBefore = 3
        cloud.note = "가족 요금제, \"4명\"\n7월에 다시 보기"
        cloud.pauses = [PausePeriod(pausedAt: try date(2026, 5, 20), resumedAt: try date(2026, 7, 10))]
        cloud.pastTerms = [
            PastTerms(
                amountMinorUnits: 9_900,
                currencyCode: "KRW",
                billingCycleCode: "monthly",
                nextRenewalAt: try date(2025, 12, 2),
                endsBeforeMonth: 2026 * 12 + 2
            )
        ]
        cloud.pastCategories = [PastCategory(categoryCode: "other", endsBeforeMonth: 2026 * 12 + 3)]
        let rent = try subscription("Rent", 500_000, start: date(2026, 1, 15), renewal: date(2026, 1, 30))
        rent.categoryCode = SpendingCategory.housing.rawValue
        let video = try subscription("Video", 17_000, start: date(2025, 10, 5), renewal: date(2025, 12, 5))
        video.setActive(false, at: try date(2025, 12, 20))
        [cloud, rent, video].forEach { container.mainContext.insert($0) }
        try container.mainContext.save()
        return container
    }

    private func subscription(
        _ name: String,
        _ amount: Int,
        start: Date,
        renewal: Date
    ) -> RecurringSubscription {
        RecurringSubscription(
            name: name,
            money: Money(minorUnits: amount, currency: .krw),
            billingCycle: .monthly,
            startedAt: start,
            nextRenewalAt: renewal,
            timeZone: calendar.timeZone
        )
    }

    private func payments(in container: ModelContainer, _ year: Int, _ month: Int) throws -> [String] {
        MonthlyPlan(
            subscriptions: try fetch(container).filter(\.hasPayments).map { try $0.planned(in: calendar) },
            monthOf: try date(year, month, 1),
            calendar: calendar
        ).payments.map {
            "\($0.name) \($0.money.minorUnits) \($0.category.rawValue) "
                + "\(calendar.component(.day, from: $0.date))"
        }.sorted()
    }

    private func exported(from container: ModelContainer, today: Date? = nil) throws -> String {
        let today = try today ?? date(2026, 12, 25)
        return try CSVExporter(calendar: calendar)
            .subscriptions(fetch(container).map { try $0.exportRow(today: today, calendar: calendar) })
            .text
    }

    private func importFile(_ text: String) throws -> SubscriptionImport {
        try SubscriptionImport(CSVDocument(parsing: Data(text.utf8)), calendar: calendar)
    }

    private func fetchInMain(_ container: ModelContainer) throws -> [RecurringSubscription] {
        try container.mainContext.fetch(FetchDescriptor<RecurringSubscription>())
    }

    private func fetch(_ container: ModelContainer) throws -> [RecurringSubscription] {
        let context = ModelContext(container)
        verificationContext = context
        return try context.fetch(FetchDescriptor<RecurringSubscription>())
    }

    private func day(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    private func calendar(in identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: identifier))
        return calendar
    }
}
