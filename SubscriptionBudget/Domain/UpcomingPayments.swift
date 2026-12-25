import Foundation

struct UpcomingPayments: Equatable, Sendable {
    static let dayCount = 7

    let firstDay: Date
    let lastDay: Date
    let payments: [PlannedPayment]

    init(subscriptions: [PlannedSubscription], from date: Date, calendar: Calendar) {
        let firstDay = calendar.startOfDay(for: date)
        let lastDay = calendar.date(byAdding: .day, value: Self.dayCount - 1, to: firstDay) ?? firstDay
        let isOneMonth = calendar.isDate(firstDay, equalTo: lastDay, toGranularity: .month)
        payments = (isOneMonth ? [firstDay] : [firstDay, lastDay])
            .flatMap {
                MonthlyPlan(subscriptions: subscriptions, monthOf: $0, calendar: calendar).payments
            }
            .filter {
                let day = calendar.startOfDay(for: $0.date)
                return day >= firstDay && day <= lastDay
            }
        self.firstDay = firstDay
        self.lastDay = lastDay
    }

    func daysUntil(_ payment: PlannedPayment, calendar: Calendar) -> Int {
        calendar.dateComponents(
            [.day], from: firstDay, to: calendar.startOfDay(for: payment.date)
        ).day ?? 0
    }

    func totalsByCurrency() throws -> [Money] {
        try SpendingCalculator.totalsByCurrency(of: payments.map(\.money))
    }
}
