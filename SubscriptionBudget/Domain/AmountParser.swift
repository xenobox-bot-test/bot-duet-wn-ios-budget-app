import Foundation

enum AmountParser {
    static func parse(_ text: String, currency: Currency, locale: Locale = .current) -> Money? {
        let grouping = locale.groupingSeparator ?? ","
        let decimal = locale.decimalSeparator ?? "."
        let compact = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: grouping, with: "")
        let parts = compact.components(separatedBy: decimal)
        guard parts.count <= 2, let whole = parts.first, isDigits(whole) else { return nil }
        let fraction = parts.count == 2 ? parts[1] : ""
        guard parts.count == 1 || isDigits(fraction) else { return nil }
        guard fraction.count <= currency.fractionDigits else { return nil }
        let padding = String(repeating: "0", count: currency.fractionDigits - fraction.count)
        guard let minorUnits = Int(whole + fraction + padding) else { return nil }
        return Money(minorUnits: minorUnits, currency: currency)
    }

    static func editableText(for money: Money, locale: Locale = .current) -> String {
        let style = Decimal.FormatStyle(locale: locale)
            .grouping(.never)
            .precision(.fractionLength(money.currency.fractionDigits))
        return money.amount.formatted(style)
    }

    private static func isDigits(_ text: String) -> Bool {
        !text.isEmpty && text.allSatisfy { ("0"..."9").contains($0) }
    }
}
