import Foundation

enum AmountShare {
    static let people = 2...20

    static func share(of text: String, among people: Int, currency: Currency, locale: Locale = .current) -> Money? {
        guard
            people > 1,
            let money = AmountParser.parse(text, currency: currency, locale: locale),
            money.minorUnits > 0
        else { return nil }
        return Money(minorUnits: (money.minorUnits + people - 1) / people, currency: currency)
    }
}
