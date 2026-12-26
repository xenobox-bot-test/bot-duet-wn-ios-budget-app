import Foundation

struct AmountQuery: Equatable, Sendable {
    private static let symbols = ["US$", "$", "₩", "€", "£", "¥", "원", "달러"]
    private static let shortestPrefix = 3

    private let digits: String

    init?(_ term: String, locale: Locale = .current) {
        var text = term.folding(options: .widthInsensitive, locale: nil)
        for symbol in Self.symbols {
            text = text.replacingOccurrences(of: symbol, with: "", options: .caseInsensitive)
        }
        text = text
            .replacingOccurrences(of: locale.groupingSeparator ?? ",", with: "")
            .replacingOccurrences(of: locale.decimalSeparator ?? ".", with: ".")
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard
            parts.count <= 2,
            let whole = parts.first, !whole.isEmpty,
            parts.allSatisfy({ $0.allSatisfy(("0"..."9").contains) })
        else { return nil }
        digits = text
    }

    func matches(_ money: Money) -> Bool {
        let fractionDigits = money.currency.fractionDigits
        let padded = String(repeating: "0", count: max(0, fractionDigits + 1 - String(money.minorUnits).count))
            + String(money.minorUnits)
        let whole = String(padded.dropLast(fractionDigits))
        let fraction = String(padded.suffix(fractionDigits))
        let amount = fraction.isEmpty ? whole : "\(whole).\(fraction)"
        if digits.count >= Self.shortestPrefix, amount.hasPrefix(digits) { return true }
        return digits == whole && fraction.allSatisfy { $0 == "0" }
    }
}
