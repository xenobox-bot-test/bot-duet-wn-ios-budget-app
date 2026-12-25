import Foundation

enum AmountParser {
    static let largestMinorUnits = 100_000_000_000_000

    static func parse(_ text: String, currency: Currency, locale: Locale = .current) -> Money? {
        let parts = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: locale.decimalSeparator ?? ".")
        guard
            parts.count <= 2,
            let whole = digits(inGrouped: parts[0], separator: locale.groupingSeparator ?? ",")
        else { return nil }
        var fraction = ""
        if parts.count == 2 {
            guard let parsed = digits(in: parts[1]) else { return nil }
            fraction = parsed
        }
        guard fraction.count <= currency.fractionDigits else { return nil }
        let padding = String(repeating: "0", count: currency.fractionDigits - fraction.count)
        guard
            let minorUnits = Int(whole + fraction + padding),
            minorUnits <= largestMinorUnits
        else { return nil }
        return Money(minorUnits: minorUnits, currency: currency)
    }

    static func editableText(for money: Money, locale: Locale = .current) -> String {
        let style = Decimal.FormatStyle(locale: locale)
            .grouping(.never)
            .precision(.fractionLength(money.currency.fractionDigits))
        return money.amount.formatted(style)
    }

    private static func digits(inGrouped text: String, separator: String) -> String? {
        let groups = text.components(separatedBy: separator)
        if groups.count > 1 {
            guard
                groups.last?.count == 3,
                groups.dropFirst().allSatisfy({ (2...3).contains($0.count) })
            else { return nil }
        }
        let parsed = groups.compactMap { digits(in: $0) }
        return parsed.count == groups.count ? parsed.joined() : nil
    }

    private static func digits(in text: String) -> String? {
        var digits = ""
        for scalar in text.unicodeScalars {
            guard
                scalar.properties.numericType == .decimal,
                let value = scalar.properties.numericValue
            else { return nil }
            digits += String(Int(value))
        }
        return digits.isEmpty ? nil : digits
    }
}
