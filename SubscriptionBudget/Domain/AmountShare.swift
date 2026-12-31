import Foundation

enum AmountShare {
    static let people = 2...20

    static func share(of text: String, among people: Int, currency: Currency, locale: Locale = .current) -> Money? {
        guard
            people > 1,
            let money = AmountParser.parse(text, currency: currency, locale: locale),
            money.minorUnits > 0
        else { return nil }
        return money.share(among: people)
    }
}

extension Money {
    func share(among people: Int) -> Money {
        let (units, rest) = minorUnits.quotientAndRemainder(dividingBy: people)
        return Money(minorUnits: units + (rest > 0 ? 1 : 0), currency: currency)
    }
}

struct SplitMessage: Equatable, Sendable {
    let title: String
    let total: Money
    let share: Money
    let people: Int

    func text(locale: Locale) -> String {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let paid = total.formatted(locale: locale)
        let subject = title.isEmpty ? paid : "\(title) \(paid)"
        return "\(subject), \(people)명이 \(share.formatted(locale: locale))씩 내면 돼요."
    }
}
