import Foundation

struct DatedAmount: Equatable, Sendable {
    let money: Money
    let date: Date
}

struct SpendingCalculator {
    let rates: ExchangeRates

    func total(of amounts: [Money], in currency: Currency) throws -> Money {
        try Money(amount: convertedSum(of: amounts, in: currency), currency: currency)
    }

    func monthlyFixedTotal(of charges: [RecurringCharge], in currency: Currency) throws -> Money {
        var total = Decimal.zero
        for cycle in BillingCycle.allCases {
            let amounts = charges.filter { $0.cycle == cycle }.map(\.money)
            total += try convertedSum(of: amounts, in: currency) / Decimal(cycle.monthsPerCycle)
        }
        return try Money(amount: total, currency: currency)
    }

    func total(
        of expenses: [DatedAmount],
        inMonthOf date: Date,
        calendar: Calendar,
        in currency: Currency
    ) throws -> Money {
        guard let month = calendar.dateInterval(of: .month, for: date) else {
            return .zero(currency)
        }
        let amounts = expenses
            .filter { $0.date >= month.start && $0.date < month.end }
            .map(\.money)
        return try total(of: amounts, in: currency)
    }

    static func monthlyFixedTotalsByCurrency(of charges: [RecurringCharge]) throws -> [Money] {
        try Currency.allCases.compactMap { currency in
            let matching = charges.filter { $0.money.currency == currency }
            guard !matching.isEmpty else { return nil }
            let calculator = SpendingCalculator(rates: try ExchangeRates(base: currency))
            return try calculator.monthlyFixedTotal(of: matching, in: currency)
        }
    }

    static func totalsByCurrency(of amounts: [Money]) throws -> [Money] {
        try Currency.allCases.compactMap { currency in
            let matching = amounts.filter { $0.currency == currency }
            guard !matching.isEmpty else { return nil }
            return try matching.reduce(.zero(currency)) { try $0.adding($1) }
        }
    }

    private func convertedSum(of amounts: [Money], in currency: Currency) throws -> Decimal {
        var subtotals: [Currency: Decimal] = [:]
        for money in amounts {
            subtotals[money.currency, default: 0] += money.amount
        }
        var total = Decimal.zero
        for (source, subtotal) in subtotals {
            total += try rates.convert(subtotal, from: source, to: currency)
        }
        return total
    }
}
