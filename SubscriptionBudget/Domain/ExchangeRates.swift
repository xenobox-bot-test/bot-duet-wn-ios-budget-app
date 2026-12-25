import Foundation

enum ExchangeRateError: Error, Equatable {
    case missingRate(Currency)
    case invalidRate(Currency)
}

struct ExchangeRates: Equatable, Sendable {
    let base: Currency
    private let ratesToBase: [Currency: Decimal]

    init(base: Currency, ratesToBase: [Currency: Decimal] = [:]) throws {
        for (currency, rate) in ratesToBase where rate.isNaN || rate <= 0 {
            throw ExchangeRateError.invalidRate(currency)
        }
        if let baseRate = ratesToBase[base], baseRate != 1 {
            throw ExchangeRateError.invalidRate(base)
        }
        self.base = base
        self.ratesToBase = ratesToBase.merging([base: 1]) { _, new in new }
    }

    func convert(_ amount: Decimal, from source: Currency, to target: Currency) throws -> Decimal {
        guard source != target else { return amount }
        return try amount * rateToBase(for: source) / rateToBase(for: target)
    }

    private func rateToBase(for currency: Currency) throws -> Decimal {
        guard let rate = ratesToBase[currency] else {
            throw ExchangeRateError.missingRate(currency)
        }
        return rate
    }
}
