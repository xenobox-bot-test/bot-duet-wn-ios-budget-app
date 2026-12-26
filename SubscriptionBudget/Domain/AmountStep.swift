import Foundation

enum AmountStep {
    static func steps(in currency: Currency) -> [Money] {
        let amounts: [Int] = switch currency {
        case .krw: [1_000, 5_000, 10_000, 50_000]
        case .jpy, .usd, .eur: [100, 500, 1_000, 5_000]
        }
        return amounts.map { Money(minorUnits: $0, currency: currency) }
    }

    static func mainSteps(in currency: Currency) -> [Money] {
        steps(in: currency).enumerated().filter { $0.offset.isMultiple(of: 2) }.map { $0.element }
    }

    static func adding(_ step: Money, to text: String, locale: Locale = .current) -> String? {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return AmountParser.editableText(for: step, locale: locale)
        }
        guard let money = AmountParser.parse(text, currency: step.currency, locale: locale) else { return nil }
        let sum = money.minorUnits + step.minorUnits
        guard sum <= AmountParser.largestMinorUnits else { return nil }
        return AmountParser.editableText(for: Money(minorUnits: sum, currency: step.currency), locale: locale)
    }
}
