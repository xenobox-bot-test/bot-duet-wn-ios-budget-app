import Foundation

struct PriceRise: Equatable, Identifiable, Sendable {
    let id: UUID
    let name: String
    let increase: Money
    let price: Money

    init?(_ subscription: PlannedSubscription, in period: Range<Date>, calendar: Calendar) {
        guard
            !subscription.pastTerms.isEmpty,
            subscription.pastTerms.allSatisfy({ $0.schedule.cycle == subscription.schedule.cycle }),
            let end = calendar.date(byAdding: .second, value: -1, to: period.upperBound),
            let payments = try? PaidSoFar(subscription, today: end, calendar: calendar).payments,
            let latest = payments.first, latest.date >= period.lowerBound,
            let earlier = payments.first(where: { $0.date < period.lowerBound }) ?? payments.last,
            earlier.money.currency == latest.money.currency,
            latest.money.minorUnits > earlier.money.minorUnits
        else { return nil }
        id = subscription.id
        name = subscription.name
        price = latest.money
        increase = Money(
            minorUnits: latest.money.minorUnits - earlier.money.minorUnits, currency: latest.money.currency
        )
    }
}
