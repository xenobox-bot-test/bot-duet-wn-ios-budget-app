import Foundation

struct WonRates: RawRepresentable, Equatable, Sendable {
    static let key = "wonRates"
    static let currencies = Currency.allCases.filter { $0 != .krw }

    private(set) var amounts: [Currency: Int] = [:]

    init() {}

    init?(rawValue: String) {
        for entry in rawValue.split(separator: ";") {
            let parts = entry.split(separator: "=")
            guard
                parts.count == 2,
                let currency = Currency(rawValue: String(parts[0])), currency != .krw,
                let amount = Int(parts[1]), amount > 0
            else { return nil }
            amounts[currency] = amount
        }
    }

    var rawValue: String {
        Self.currencies
            .compactMap { currency in amounts[currency].map { "\(currency.rawValue)=\($0)" } }
            .joined(separator: ";")
    }

    static func unit(of currency: Currency) -> Int {
        currency == .jpy ? 100 : 1
    }

    func text(for currency: Currency, locale: Locale = .current) -> String {
        guard let amount = amounts[currency] else { return "" }
        let text = AmountParser.editableText(for: Money(minorUnits: amount, currency: .usd), locale: locale)
        let zeros = "\(locale.decimalSeparator ?? ".")00"
        return text.hasSuffix(zeros) ? String(text.dropLast(zeros.count)) : text
    }

    mutating func set(_ text: String, for currency: Currency, locale: Locale = .current) {
        let money = AmountParser.parse(text, currency: .usd, locale: locale)
        amounts[currency] = money.flatMap { $0.minorUnits > 0 ? $0.minorUnits : nil }
    }

    func won(for money: Money) -> Money? {
        money.currency == .krw ? nil : total(of: [money])
    }

    func total(of money: [Money]) -> Money? {
        let rates = Dictionary(uniqueKeysWithValues: amounts.map { currency, amount in
            (currency, Decimal(amount) / 100 / Decimal(Self.unit(of: currency)))
        })
        guard let exchange = try? ExchangeRates(base: .krw, ratesToBase: rates) else { return nil }
        return try? SpendingCalculator(rates: exchange).total(of: money, in: .krw)
    }
}

extension UserDefaults {
    static var app: UserDefaults {
        #if DEBUG
        if
            let store = ProcessInfo.processInfo.environment["UITEST_STORE"],
            let defaults = UserDefaults(suiteName: store)
        {
            return defaults
        }
        #endif
        return .standard
    }
}
