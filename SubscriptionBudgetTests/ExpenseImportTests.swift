import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class ExpenseImportTests: XCTestCase {
    private var calendar: Calendar!
    private var verificationContext: ModelContext?

    override func setUpWithError() throws {
        calendar = try calendar(in: "Asia/Seoul")
    }

    func testExportedExpensesComeBackUnchanged() throws {
        let source = try AppStore.openInMemory()
        let recorded = try trickyExpenses()
        try add(recorded, to: source)

        let target = try AppStore.openInMemory()
        let file = try importFile(exported(from: source))
        XCTAssertEqual(file.rejectedRows, [])
        let count = try ExpenseStore(context: target.mainContext).addNewRows(in: file, calendar: calendar)

        XCTAssertEqual(count, recorded.count)
        XCTAssertEqual(try exported(from: target), try exported(from: source))
        XCTAssertEqual(
            try fetch(target).map { try $0.values(in: calendar) }.map(withoutTime).sorted(by: order),
            recorded.map(withoutTime).sorted(by: order)
        )
    }

    func testImportingTheSameFileTwiceAddsNothing() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let coffee = "2026-12-01,커피,food,4500,KRW,\r\n"
        let file = try importFile(header + coffee + coffee + "2026-12-02,책,other,9.99,USD,선물\r\n")

        XCTAssertEqual(try store.addNewRows(in: file, calendar: calendar), 3)
        XCTAssertEqual(try store.plan(for: file, calendar: calendar).newRows, [])
        XCTAssertEqual(try store.addNewRows(in: file, calendar: calendar), 0)
        XCTAssertEqual(try fetch(container).count, 3)

        let more = try importFile(header + coffee + coffee + coffee)
        XCTAssertEqual(try store.plan(for: more, calendar: calendar).newRows.map(\.id), [4])
    }

    func testOwnExportAddsNothingInAnyTimeZone() throws {
        let container = try AppStore.openInMemory()
        try add(trickyExpenses(), to: container)
        for zone in ["Asia/Seoul", "America/Los_Angeles", "Pacific/Kiritimati"] {
            calendar = try calendar(in: zone)
            let file = try importFile(exported(from: container))
            XCTAssertEqual(
                try ExpenseStore(context: container.mainContext).plan(for: file, calendar: calendar).newRows,
                [],
                zone
            )
        }
    }

    func testExpenseEditedAfterExportIsKeptAndShown() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let edited = try store.add(values("점심", 9_000), calendar: calendar)
        try store.add(values("커피", 4_500), calendar: calendar)
        let file = try importFile(exported(from: container))
        let current = try values("점심", 9_500, note: "팁 포함")
        try store.update(edited, with: current, calendar: calendar)

        let plan = try store.plan(for: file, calendar: calendar)
        XCTAssertEqual(plan.newRows, [])
        XCTAssertEqual(plan.unchangedCount, 1)
        XCTAssertEqual(plan.conflicts.map(\.recorded), [current])
        XCTAssertEqual(plan.conflicts.map(\.row.values.money), [Money(minorUnits: 9_000, currency: .krw)])
        XCTAssertEqual(try store.addNewRows(in: file, calendar: calendar), 0)
        XCTAssertEqual(
            try fetch(container).map { try $0.money().minorUnits }.sorted(),
            [4_500, 9_500]
        )
    }

    func testFilesWithoutIdentifiersMatchByContentOnly() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let old = try importFile(header + "2026-12-01,점심,food,9000,KRW,\r\n")
        XCTAssertEqual(old.missingColumns, ["id"])
        try store.addNewRows(in: old, calendar: calendar)
        XCTAssertEqual(try store.plan(for: old, calendar: calendar).unchangedCount, 1)

        try store.update(XCTUnwrap(fetchInMain(container).first), with: values("점심", 9_500), calendar: calendar)
        XCTAssertEqual(try store.plan(for: old, calendar: calendar).newRows.map(\.id), [2])
    }

    func testRepeatedOrForeignIdentifiersNeverReplaceARecord() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let id = UUID().uuidString
        let file = try importFile(
            "date,title,category,amount,currency,note,id\r\n"
                + "2026-12-01,첫째,food,1000,KRW,,\(id)\r\n"
                + "2026-12-02,둘째,food,2000,KRW,,\(id.lowercased())\r\n"
                + "2026-12-03,셋째,food,3000,KRW,,17\r\n"
        )
        XCTAssertEqual(try store.addNewRows(in: file, calendar: calendar), 3)
        XCTAssertEqual(try fetch(container).map(\.title).sorted(), ["둘째", "셋째", "첫째"])
        XCTAssertEqual(try store.plan(for: file, calendar: calendar).unchangedCount, 3)
    }

    func testUnreadableRecordWithTheSameIdentifierIsLeftAlone() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let expense = try store.add(values("점심", 9_000), calendar: calendar)
        let file = try importFile(exported(from: container))
        expense.currencyCode = "XXX"
        try container.mainContext.save()

        let plan = try store.plan(for: file, calendar: calendar)
        XCTAssertEqual(plan.conflicts.map(\.recorded), [nil])
        XCTAssertEqual(try store.addNewRows(in: file, calendar: calendar), 0)
        XCTAssertEqual(try fetch(container).map(\.currencyCode), ["XXX"])
    }

    func testRejectedRowsKeepTheirSpreadsheetNumberAndReason() throws {
        let file = try importFile(
            header
                + "2026-12-01,\"두\n줄\",food,1000,KRW,\n"
                + "\n"
                + "2026-02-29,a,food,1000,KRW,\n"
                + "12/25/2026,a,food,1000,KRW,\n"
                + "2026-12-01, ,food,1000,KRW,\n"
                + "2026-12-01,a,snack,1000,KRW,\n"
                + "2026-12-01,a,food,1000,GBP,\n"
                + "2026-12-01,a,food,10.5,KRW,\n"
                + "2026-12-01,a,food,0,KRW,\n"
                + "2026-12-01,a,food,-5,USD,\n"
                + "2026-12-01,a,food,1000,KRW,b,c\n"
                + "2026-12-01\n"
        )
        XCTAssertEqual(file.rows.map(\.id), [2])
        XCTAssertEqual(file.rows.first?.values.title, "두\n줄")
        let expected: [(Int, ImportProblem)] = [
            (4, .invalidDate("2026-02-29")),
            (5, .invalidDate("12/25/2026")),
            (6, .emptyTitle),
            (7, .unknownCategory("snack")),
            (8, .unknownCurrency("GBP")),
            (9, .invalidAmount("10.5")),
            (10, .invalidAmount("0")),
            (11, .invalidAmount("-5")),
            (12, .tooManyFields),
            (13, .emptyTitle)
        ]
        XCTAssertEqual(file.rejectedRows.map(\.id), expected.map { $0.0 })
        XCTAssertEqual(file.rejectedRows.map(\.problem), expected.map { $0.1 })
    }

    func testFilesSavedBySpreadsheetsAreRead() throws {
        let file = try importFile(
            "Note,Amount,CURRENCY,Date,Title,Category,extra\n"
                + ",\"12,000\",krw,2028/2/29,a,Food,1\n"
                + ",3.5,usd,2026. 12. 5.,b,other,\n"
                + ",,,,,,\n"
                + "끝,7,JPY,2026-12-31,c,health,"
        )
        XCTAssertEqual(file.rejectedRows, [])
        XCTAssertEqual(
            file.rows.map(\.values.money),
            [
                Money(minorUnits: 12_000, currency: .krw),
                Money(minorUnits: 350, currency: .usd),
                Money(minorUnits: 7, currency: .jpy)
            ]
        )
        XCTAssertEqual(
            file.rows.map { calendar.startOfDay(for: $0.values.spentAt) },
            try [day(2028, 2, 29), day(2026, 12, 5), day(2026, 12, 31)]
        )
    }

    func testDatesStayGregorianForOtherCalendars() throws {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = calendar.timeZone
        let file = try ExpenseImport(
            CSVDocument(parsing: Data((header + "2026-12-25,a,food,1,KRW,").utf8)),
            calendar: buddhist
        )
        XCTAssertEqual(
            file.rows.map { calendar.startOfDay(for: $0.values.spentAt) },
            [try day(2026, 12, 25)]
        )
    }

    func testUnreadableFilesAreRefusedAsAWhole() throws {
        XCTAssertThrowsError(try importFile("name,amount\nMusic,1\n")) { error in
            XCTAssertEqual(
                error as? ImportError,
                .missingColumns(["date", "title", "category", "currency", "note"])
            )
        }
        XCTAssertThrowsError(try importFile("")) { error in
            XCTAssertEqual(error as? ImportError, .missingColumns(CSVExporter.expenseColumns))
        }
        XCTAssertThrowsError(try importFile(header + "a\n\"b,c\nd,e\n")) { error in
            XCTAssertEqual(error as? CSVError, .unclosedQuote(row: 3))
        }
        let korean: [UInt8] = [0xC1, 0xA1, 0xBD, 0xC9]
        XCTAssertThrowsError(try CSVDocument(parsing: Data(header.utf8) + Data(korean))) { error in
            XCTAssertEqual(error as? CSVError, .notUTF8)
        }
    }

    func testFailedSaveAddsNothing() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        let first = try AppStore.open(at: url)
        try add([values("원래 기록", 1_000)], to: first)

        let readOnly = try ModelContainer(
            for: Schema(versionedSchema: AppSchemaLatest.self),
            configurations: ModelConfiguration(url: url, allowsSave: false)
        )
        let store = ExpenseStore(context: readOnly.mainContext)
        let file = try importFile(header + (1...50).map { "2026-12-01,지출 \($0),food,1000,KRW,\n" }.joined())
        XCTAssertThrowsError(try store.addNewRows(in: file, calendar: calendar))
        XCTAssertFalse(readOnly.mainContext.hasChanges)
        XCTAssertEqual(try store.plan(for: file, calendar: calendar).newRows.count, 50)
        XCTAssertEqual(try fetch(first).map(\.title), ["원래 기록"])
    }

    func testAnyTextSurvivesWritingAndReading() throws {
        let alphabet = ["\"", ",", "\r", "\n", "\r\n", "'", "=", "-", "\t", " ", "a", "가", "🍱", "\u{301}"]
        var state: UInt64 = 20_261_225
        func next(_ limit: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((state >> 33) % UInt64(limit))
        }
        for _ in 0..<500 {
            let rows = (0..<3).map { _ in
                (0..<3).map { _ in (0..<next(6)).map { _ in alphabet[next(alphabet.count)] }.joined() }
            }
            let document = CSVDocument(header: ["a", "b", "c"], rows: rows)
            XCTAssertEqual(try CSVDocument(parsing: document.data), document, document.text.debugDescription)
        }
    }

    private let header = "date,title,category,amount,currency,note\r\n"

    private func trickyExpenses() throws -> [ValidExpense] {
        try [
            values("점심", 12_000, category: .food, note: "팀, 회식"),
            values("점심", 12_000, category: .food, note: "팀, 회식"),
            values("=SUM(A1)", 1, note: "-5"),
            values("'=1", 2, note: "'인용'"),
            values("\"따옴표\"", 3, note: "두\n줄"),
            values("Book", 123_450, .usd, category: .productivity),
            values("Cent", 1, .eur),
            values("라멘", 900, .jpy, on: day(2028, 2, 29)),
            values("밤 11시", 5, on: day(2026, 12, 31).addingTimeInterval(23.9 * 3_600)),
            values("상한", AmountParser.largestMinorUnits, on: day(2026, 1, 1))
        ]
    }

    private func values(
        _ title: String,
        _ minorUnits: Int,
        _ currency: Currency = .krw,
        category: SpendingCategory = .other,
        note: String = "",
        on date: Date? = nil
    ) throws -> ValidExpense {
        ValidExpense(
            title: title,
            money: Money(minorUnits: minorUnits, currency: currency),
            spentAt: try date ?? day(2026, 12, 25),
            category: category,
            note: note
        )
    }

    private func withoutTime(_ values: ValidExpense) -> ValidExpense {
        ValidExpense(
            title: values.title,
            money: values.money,
            spentAt: calendar.startOfDay(for: values.spentAt),
            category: values.category,
            note: values.note
        )
    }

    private func order(_ first: ValidExpense, _ second: ValidExpense) -> Bool {
        (first.title, first.spentAt) < (second.title, second.spentAt)
    }

    private func add(_ expenses: [ValidExpense], to container: ModelContainer) throws {
        let store = ExpenseStore(context: container.mainContext)
        for values in expenses {
            try store.add(values, calendar: calendar)
        }
    }

    private func exported(from container: ModelContainer) throws -> String {
        try CSVExporter(calendar: calendar)
            .expenses(fetch(container).map { try $0.exportRow(calendar: calendar) })
            .text
    }

    private func importFile(_ text: String) throws -> ExpenseImport {
        try ExpenseImport(CSVDocument(parsing: Data(text.utf8)), calendar: calendar)
    }

    private func fetchInMain(_ container: ModelContainer) throws -> [Expense] {
        try container.mainContext.fetch(FetchDescriptor<Expense>())
    }

    private func fetch(_ container: ModelContainer) throws -> [Expense] {
        let context = ModelContext(container)
        verificationContext = context
        return try context.fetch(FetchDescriptor<Expense>())
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    private func calendar(in identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: identifier))
        return calendar
    }
}
