import Foundation

enum MoneyError: Error, Equatable {
    case currencyMismatch(Currency, Currency)
    case amountOutOfRange
}

struct Money: Equatable, Hashable, Sendable {
    let minorUnits: Int
    let currency: Currency

    init(minorUnits: Int, currency: Currency) {
        self.minorUnits = minorUnits
        self.currency = currency
    }

    init(amount: Decimal, currency: Currency) throws {
        var scaled = amount * pow(Decimal(10), currency.fractionDigits)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        guard let minorUnits = Int(NSDecimalNumber(decimal: rounded).stringValue) else {
            throw MoneyError.amountOutOfRange
        }
        self.init(minorUnits: minorUnits, currency: currency)
    }

    static func zero(_ currency: Currency) -> Money {
        Money(minorUnits: 0, currency: currency)
    }

    var amount: Decimal {
        Decimal(minorUnits) / pow(Decimal(10), currency.fractionDigits)
    }

    func adding(_ other: Money) throws -> Money {
        guard currency == other.currency else {
            throw MoneyError.currencyMismatch(currency, other.currency)
        }
        let (sum, overflow) = minorUnits.addingReportingOverflow(other.minorUnits)
        guard !overflow else { throw MoneyError.amountOutOfRange }
        return Money(minorUnits: sum, currency: currency)
    }

    func formatted(locale: Locale = .current) -> String {
        amount.formatted(.currency(code: currency.rawValue).locale(locale))
    }
}

extension Array where Element == Money {
    func formattedList(locale: Locale = .current) -> String {
        isEmpty
            ? Money.zero(.krw).formatted(locale: locale)
            : map { $0.formatted(locale: locale) }.joined(separator: " + ")
    }
}
