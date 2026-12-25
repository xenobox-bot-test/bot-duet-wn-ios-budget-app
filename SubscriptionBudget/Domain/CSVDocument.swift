import Foundation

enum CSVError: Error, Equatable {
    case notUTF8
    case unclosedQuote(row: Int)
}

struct CSVDocument: Equatable, Sendable {
    private static let byteOrderMark = Data([0xEF, 0xBB, 0xBF])

    let header: [String]
    let rows: [[String]]

    init(header: [String], rows: [[String]]) {
        self.header = header
        self.rows = rows
    }

    init(parsing data: Data) throws {
        let content = data.starts(with: Self.byteOrderMark)
            ? data.dropFirst(Self.byteOrderMark.count)
            : data
        guard String(data: content, encoding: .utf8) != nil else { throw CSVError.notUTF8 }
        let records = try Self.records(in: [UInt8](content))
        header = records.first ?? []
        rows = Array(records.dropFirst())
    }

    var text: String {
        ([header] + rows)
            .map { $0.map(Self.escaped).joined(separator: ",") + "\r\n" }
            .joined()
    }

    var data: Data {
        Self.byteOrderMark + Data(text.utf8)
    }

    private static func records(in bytes: [UInt8]) throws -> [[String]] {
        let quote = UInt8(ascii: "\""), comma = UInt8(ascii: ",")
        let carriageReturn = UInt8(ascii: "\r"), lineFeed = UInt8(ascii: "\n")
        var records: [[String]] = []
        var record: [String] = []
        var field: [UInt8] = []
        var isQuoted = false
        var index = 0

        func endField() {
            record.append(restored(String(decoding: field, as: UTF8.self)))
            field.removeAll(keepingCapacity: true)
        }
        func endRecord() {
            endField()
            records.append(record)
            record = []
        }

        while index < bytes.count {
            let byte = bytes[index]
            index += 1
            let next = index < bytes.count ? bytes[index] : nil
            if isQuoted {
                if byte != quote {
                    field.append(byte)
                } else if next == quote {
                    field.append(quote)
                    index += 1
                } else {
                    isQuoted = false
                }
            } else if byte == quote, field.isEmpty {
                isQuoted = true
            } else if byte == comma {
                endField()
            } else if byte == carriageReturn || byte == lineFeed {
                if byte == carriageReturn, next == lineFeed { index += 1 }
                endRecord()
            } else {
                field.append(byte)
            }
        }
        guard !isQuoted else { throw CSVError.unclosedQuote(row: records.count + 1) }
        if !field.isEmpty || !record.isEmpty { endRecord() }
        return records
    }

    private static func escaped(_ field: String) -> String {
        let safe = isFormula(field) ? "'" + field : field
        guard safe.unicodeScalars.contains(where: { "\",\r\n".unicodeScalars.contains($0) }) else {
            return safe
        }
        var quoted = "\"".unicodeScalars
        for scalar in safe.unicodeScalars {
            if scalar == "\"" { quoted.append(scalar) }
            quoted.append(scalar)
        }
        quoted.append("\"")
        return String(quoted)
    }

    private static func restored(_ field: String) -> String {
        guard field.unicodeScalars.first == "'", isFormula(field) else { return field }
        return String(field.unicodeScalars.dropFirst())
    }

    private static func isFormula(_ field: String) -> Bool {
        guard let first = field.unicodeScalars.first(where: { $0 != "'" }) else { return false }
        return "=+-@\t\r".unicodeScalars.contains(first)
    }
}
