import Foundation

extension RecurringCharge {
    func yearlyCost() throws -> Money {
        let (amount, overflow) = money.minorUnits.multipliedReportingOverflow(by: 12 / cycle.monthsPerCycle)
        guard !overflow else { throw MoneyError.amountOutOfRange }
        return Money(minorUnits: amount, currency: money.currency)
    }
}

extension SpendingCalculator {
    static func yearlyFixedTotalsByCurrency(of charges: [RecurringCharge]) throws -> [Money] {
        try totalsByCurrency(of: charges.map { try $0.yearlyCost() })
    }
}

struct PaidSoFar: Equatable, Sendable {
    static let longestHistory = 1_200

    let payments: [PlannedPayment]
    let totals: [Money]

    var count: Int { payments.count }

    init(_ subscription: PlannedSubscription, today: Date, calendar: Calendar) throws {
        let distance = MonthIndex.of(today, calendar: calendar)
            - MonthIndex.of(subscription.schedule.startedAt, calendar: calendar)
        let thisMonth = calendar.dateInterval(of: .month, for: today)?.start ?? today
        payments = (0...max(0, min(distance, Self.longestHistory))).compactMap { months -> PlannedPayment? in
            guard
                let month = calendar.date(byAdding: .month, value: -months, to: thisMonth),
                let payment = subscription.payment(inMonthOf: month, calendar: calendar),
                payment.date <= today
            else { return nil }
            return payment
        }
        totals = try SpendingCalculator.totalsByCurrency(of: payments.map(\.money))
    }
}
