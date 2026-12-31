import Foundation

enum ImportError: Error, Equatable {
    case tooLarge(limit: Int)
    case missingColumns([String])
}

enum ImportProblem: Error, Equatable, Sendable {
    case tooManyFields
    case invalidDate(String)
    case emptyTitle
    case emptyName
    case unknownCategory(String)
    case unknownCurrency(String)
    case invalidAmount(String)
    case unknownCycle(String)
    case unknownActivity(String)
    case renewalBeforeStart
    case invalidDetail(column: String, String)
}

struct ImportRow<Values: Equatable & Sendable>: Equatable, Identifiable, Sendable {
    let id: Int
    var recordID: UUID?
    let values: Values
}

struct RejectedRow: Equatable, Identifiable, Sendable {
    let id: Int
    let problem: ImportProblem
}

struct ImportFile<Values: Equatable & Sendable>: Equatable, Sendable {
    let rows: [ImportRow<Values>]
    let rejectedRows: [RejectedRow]
    let missingColumns: Set<String>

    init(
        _ document: CSVDocument,
        required: [String],
        optional: [String],
        calendar: Calendar,
        read: (CSVRow) throws -> Values
    ) throws {
        let columns = CSVColumns(document.header, calendar: calendar)
        let missing = required.filter { !columns.contains($0) }
        guard missing.isEmpty else { throw ImportError.missingColumns(missing) }
        var rows: [ImportRow<Values>] = []
        var rejectedRows: [RejectedRow] = []
        for (index, fields) in document.rows.enumerated()
        where !fields.allSatisfy({ $0.allSatisfy(\.isWhitespace) }) {
            let number = index + 2
            do {
                let row = try CSVRow(columns: columns, fields: fields)
                rows.append(
                    ImportRow(
                        id: number,
                        recordID: UUID(uuidString: row.text("id")),
                        values: try read(row)
                    )
                )
            } catch let problem as ImportProblem {
                rejectedRows.append(RejectedRow(id: number, problem: problem))
            }
        }
        self.rows = rows
        self.rejectedRows = rejectedRows
        missingColumns = Set(optional.filter { !columns.contains($0) })
    }
}

enum ImportSource {
    static let largestFileSize = 10_000_000

    static func read<Values>(
        _ url: URL,
        as make: @Sendable (CSVDocument) throws -> ImportFile<Values>
    ) async throws -> ImportFile<Values> {
        try make(CSVDocument(parsing: contents(of: url, upTo: largestFileSize)))
    }

    static func contents(of url: URL, upTo limit: Int) throws -> Data {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer {
            if isScoped { url.stopAccessingSecurityScopedResource() }
        }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= limit else { throw ImportError.tooLarge(limit: limit) }
        return try Data(contentsOf: url)
    }
}

struct CSVColumns {
    fileprivate let indices: [String: Int]
    fileprivate let count: Int
    fileprivate let calendar: Calendar

    init(_ header: [String], calendar: Calendar) {
        let names = header.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        indices = Dictionary(zip(names, names.indices)) { first, _ in first }
        count = header.count
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        self.calendar = gregorian
    }

    func contains(_ name: String) -> Bool {
        indices[name] != nil
    }
}

struct CSVRow {
    private static let locale = Locale(identifier: "en_US")

    private let columns: CSVColumns
    private let fields: [String]

    init(columns: CSVColumns, fields: [String]) throws {
        guard fields.dropFirst(columns.count).allSatisfy(\.isEmpty) else {
            throw ImportProblem.tooManyFields
        }
        self.columns = columns
        self.fields = fields
    }

    func text(_ name: String) -> String {
        guard let index = columns.indices[name], fields.indices.contains(index) else { return "" }
        return fields[index].trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func title(_ name: String) throws -> String {
        let title = text(name)
        guard !title.isEmpty else { throw ImportProblem.emptyTitle }
        return title
    }

    func day(_ name: String) throws -> Date {
        guard let day = self.day(from: text(name)) else {
            throw ImportProblem.invalidDate(text(name))
        }
        return day
    }

    func optionalDay(_ name: String) throws -> Date? {
        text(name).isEmpty ? nil : try day(name)
    }

    func category() throws -> SpendingCategory {
        guard let category = SpendingCategory(rawValue: text("category").lowercased()) else {
            throw ImportProblem.unknownCategory(text("category"))
        }
        return category
    }

    func money() throws -> Money {
        guard let currency = Currency(rawValue: text("currency").uppercased()) else {
            throw ImportProblem.unknownCurrency(text("currency"))
        }
        guard let money = self.money(text("amount"), currency: currency) else {
            throw ImportProblem.invalidAmount(text("amount"))
        }
        return money
    }

    func money(_ text: String, currency: Currency) -> Money? {
        AmountParser.parse(text, currency: currency, locale: Self.locale)
            .flatMap { $0.minorUnits > 0 ? $0 : nil }
    }

    func day(from text: String) -> Date? {
        let calendar = columns.calendar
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
