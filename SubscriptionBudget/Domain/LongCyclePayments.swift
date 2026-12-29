import Foundation

struct LongCyclePayment: Equatable, Identifiable, Sendable {
    let payment: PlannedPayment
    let cycle: BillingCycle
    let distance: DayDistance

    var id: UUID { payment.id }
}

struct LongCyclePayments: Equatable, Sendable {
    static let monthCount = 3

    let payments: [LongCyclePayment]

    init(subscriptions: [PlannedSubscription], after today: Date, calendar: Calendar) {
        let thisMonth = calendar.dateInterval(of: .month, for: today)?.start ?? today
        let cycles = Dictionary(
            subscriptions.map { ($0.id, $0.schedule.cycle) },
            uniquingKeysWith: { first, _ in first }
        )
        let longCycles = subscriptions.filter { $0.schedule.cycle != .monthly }
        payments = (1...Self.monthCount)
            .compactMap { calendar.date(byAdding: .month, value: $0, to: thisMonth) }
            .flatMap {
                MonthlyPlan(subscriptions: longCycles, monthOf: $0, calendar: calendar).payments
            }
            .compactMap { payment in
                cycles[payment.id].map {
                    LongCyclePayment(
                        payment: payment,
                        cycle: $0,
                        distance: DayDistance(from: today, to: payment.date, calendar: calendar)
                    )
                }
            }
    }

    func totalsByCurrency() throws -> [Money] {
        try SpendingCalculator.totalsByCurrency(of: payments.map(\.payment.money))
    }
}
