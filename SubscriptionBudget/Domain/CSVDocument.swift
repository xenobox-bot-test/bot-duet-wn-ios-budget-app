import Foundation

struct CSVDocument: Equatable, Sendable {
    let header: [String]
    let rows: [[String]]

    var text: String {
        ([header] + rows)
            .map { $0.map(Self.escaped).joined(separator: ",") + "\r\n" }
            .joined()
    }

    var data: Data {
        Data([0xEF, 0xBB, 0xBF]) + Data(text.utf8)
    }

    private static func escaped(_ field: String) -> String {
        let safe = neutralized(field)
        let needsQuotes = safe.unicodeScalars.contains { "\",\r\n".unicodeScalars.contains($0) }
        guard needsQuotes else { return safe }
        return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func neutralized(_ field: String) -> String {
        guard let first = field.unicodeScalars.first else { return field }
        return "=+-@\t\r".unicodeScalars.contains(first) ? "'" + field : field
    }
}
