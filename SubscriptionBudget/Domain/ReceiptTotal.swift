import CoreGraphics
import Foundation

struct ReceiptPiece: Equatable, Sendable {
    let text: String
    let box: CGRect
}

enum ReceiptTotal {
    private static let paidWords = ["결제금액", "승인금액", "받을금액", "청구금액", "결제할금액"]
    private static let totalWords = ["합계", "총액", "총금액"]
    private static let otherWords = ["부가세", "과세", "면세", "할인", "소계", "거스름"]
    private static let smallest = 100

    static func money(in pieces: [ReceiptPiece]) -> Money? {
        let lines = rows(of: pieces)
        let found = amount(in: lines, after: paidWords) ?? amount(in: lines, after: totalWords)
        return found.map { Money(minorUnits: $0, currency: .krw) }
    }

    static func rows(of pieces: [ReceiptPiece]) -> [String] {
        var rows: [[ReceiptPiece]] = []
        for piece in pieces.sorted(by: { $0.box.midY > $1.box.midY }) {
            if let first = rows.last?.first,
               abs(first.box.midY - piece.box.midY) < min(first.box.height, piece.box.height) / 2 {
                rows[rows.count - 1].append(piece)
            } else {
                rows.append([piece])
            }
        }
        return rows.map { row in
            row.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: " ")
        }
    }

    private static func amount(in rows: [String], after words: [String]) -> Int? {
        rows.compactMap { row -> Int? in
            let compact = row.filter { !$0.isWhitespace }
            guard
                words.contains(where: { compact.contains($0) }),
                !otherWords.contains(where: { compact.contains($0) })
            else { return nil }
            return lastAmount(in: row)
        }
        .last
    }

    private static func lastAmount(in row: String) -> Int? {
        let grouped = row.replacingOccurrences(
            of: "(?<=[0-9])\\s*[,.]\\s*(?=[0-9]{3}(?![0-9]))",
            with: "",
            options: .regularExpression
        )
        return grouped
            .split { !("0"..."9").contains($0) }
            .compactMap { Int($0) }
            .last { (smallest...AmountParser.largestMinorUnits).contains($0) }
    }
}
