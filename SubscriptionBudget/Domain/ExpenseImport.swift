import Foundation

enum ExpenseImportError: Error, Equatable {
    case tooLarge
    case missingColumns([String])
}

enum ExpenseImportProblem: Error, Equatable, Sendable {
    case tooManyFields
    case invalidDate(String)
    case emptyTitle
    case unknownCategory(String)
    case unknownCurrency(String)
    case invalidAmount(String)
}

struct ExpenseImport: Equatable, Sendable {
    struct Row: Equatable, Identifiable, Sendable {
        let id: Int
        let values: ValidExpense
    }

    struct RejectedRow: Equatable, Identifiable, Sendable {
        let id: Int
        let problem: ExpenseImportProblem
    }

    static let largestFileSize = 10_000_000

    let rows: [Row]
    let rejectedRows: [RejectedRow]

    init(_ document: CSVDocument, calendar: Calendar) throws {
        let reader = try ExpenseRowReader(header: document.header, calendar: calendar)
        var rows: [Row] = []
        var rejectedRows: [RejectedRow] = []
        for (index, fields) in document.rows.enumerated()
        where !fields.allSatisfy({ $0.allSatisfy(\.isWhitespace) }) {
            let number = index + 2
            do {
                rows.append(Row(id: number, values: try reader.values(in: fields)))
            } catch let problem as ExpenseImportProblem {
                rejectedRows.append(RejectedRow(id: number, problem: problem))
            }
        }
        self.rows = rows
        self.rejectedRows = rejectedRows
    }

    static func read(_ url: URL, calendar: Calendar) async throws -> ExpenseImport {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer {
            if isScoped { url.stopAccessingSecurityScopedResource() }
        }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= largestFileSize else { throw ExpenseImportError.tooLarge }
        let document = try CSVDocument(parsing: Data(contentsOf: url))
        return try ExpenseImport(document, calendar: calendar)
    }

    func newRows(besides recorded: [ValidExpense], calendar: Calendar) -> [Row] {
        var remaining: [ExpenseIdentity: Int] = [:]
        for values in recorded {
            remaining[ExpenseIdentity(values, calendar: calendar), default: 0] += 1
        }
        return rows.filter { row in
            let identity = ExpenseIdentity(row.values, calendar: calendar)
            guard let count = remaining[identity], count > 0 else { return true }
            remaining[identity] = count - 1
            return false
        }
    }
}

private struct ExpenseIdentity: Hashable {
    let day: Date
    let title: String
    let money: Money
    let category: SpendingCategory
    let note: String

    init(_ values: ValidExpense, calendar: Calendar) {
        day = calendar.startOfDay(for: values.spentAt)
        title = values.title.trimmingCharacters(in: .whitespacesAndNewlines)
        money = values.money
        category = values.category
        note = values.note.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct ExpenseRowReader {
    private let columns: [String: Int]
    private let fieldCount: Int
    private let calendar: Calendar
    private let locale = Locale(identifier: "en_US")

    init(header: [String], calendar: Calendar) throws {
        let names = header.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        columns = Dictionary(zip(names, names.indices)) { first, _ in first }
        let missing = CSVExporter.expenseHeader.filter { !names.contains($0) }
        guard missing.isEmpty else { throw ExpenseImportError.missingColumns(missing) }
        fieldCount = header.count
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        self.calendar = gregorian
    }

    func values(in fields: [String]) throws -> ValidExpense {
        func field(_ name: String) -> String {
            guard let index = columns[name], fields.indices.contains(index) else { return "" }
            return fields[index].trimmingCharacters(in: .whitespacesAndNewlines)
        }
        func required<Value>(_ value: Value?, _ problem: ExpenseImportProblem) throws -> Value {
            guard let value else { throw problem }
            return value
        }

        guard fields.dropFirst(fieldCount).allSatisfy(\.isEmpty) else {
            throw ExpenseImportProblem.tooManyFields
        }
        let spentAt = try required(day(field("date")), .invalidDate(field("date")))
        let title = field("title")
        guard !title.isEmpty else { throw ExpenseImportProblem.emptyTitle }
        let category = try required(
            SpendingCategory(rawValue: field("category").lowercased()),
            .unknownCategory(field("category"))
        )
        let currency = try required(
            Currency(rawValue: field("currency").uppercased()),
            .unknownCurrency(field("currency"))
        )
        let money = try required(
            AmountParser.parse(field("amount"), currency: currency, locale: locale)
                .flatMap { $0.minorUnits > 0 ? $0 : nil },
            .invalidAmount(field("amount"))
        )
        return ValidExpense(
            title: title,
            money: money,
            spentAt: spentAt,
            category: category,
            note: field("note")
        )
    }

    private func day(_ text: String) -> Date? {
        let parts = text.split { "-/. ".contains($0) }
        guard
            parts.count == 3,
            parts[0].count == 4,
            parts.dropFirst().allSatisfy({ $0.count <= 2 }),
            let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
            let date = calendar.date(
                from: DateComponents(year: year, month: month, day: day, hour: 12)
            )
        else { return nil }
        let actual = calendar.dateComponents([.era, .year, .month, .day], from: date)
        let isSameDay = actual.era == 1
            && actual.year == year
            && actual.month == month
            && actual.day == day
        return isSameDay ? date : nil
    }
}
