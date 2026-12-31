import Foundation

struct YearlyPlan: Equatable, Sendable {
    let price: Money
    let currentCost: Money
    let monthlyShare: Money
    let cheaperAfterMonths: Int?

    init?(price: Money, insteadOf charge: RecurringCharge) {
        guard
            price.minorUnits > 0,
            charge.money.minorUnits > 0,
            price.currency == charge.money.currency,
            let cost = try? charge.yearlyCost()
        else { return nil }
        self.price = price
        currentCost = cost
        monthlyShare = Money(minorUnits: price.minorUnits / 12, currency: price.currency)
        let months = price.minorUnits / charge.money.minorUnits
        cheaperAfterMonths = charge.cycle == .monthly && (1..<12).contains(months) ? months : nil
    }

    var saving: Money {
        Money(minorUnits: currentCost.minorUnits - price.minorUnits, currency: price.currency)
    }

    var savingPercent: Int {
        Int(Double(saving.minorUnits) / Double(currentCost.minorUnits) * 100)
    }

    func headline(locale: Locale) -> String {
        guard saving.minorUnits != 0 else { return "1년 비용이 같아요" }
        let amount = Money(minorUnits: abs(saving.minorUnits), currency: saving.currency)
            .formatted(locale: locale)
        return saving.minorUnits > 0 ? "1년에 \(amount) 아껴요 (\(savingPercent)%)" : "1년에 \(amount) 더 내요"
    }
}
