import Foundation

struct RenewalSchedule: Equatable, Sendable {
    let cycle: BillingCycle
    let startedAt: Date
    let nextRenewalAt: Date

    func paymentDate(inMonthOf date: Date, calendar: Calendar) -> Date? {
        guard
            let targetMonth = calendar.dateInterval(of: .month, for: date)?.start,
            let renewalMonth = calendar.dateInterval(of: .month, for: nextRenewalAt)?.start,
            let offset = calendar.dateComponents([.month], from: renewalMonth, to: targetMonth).month,
            offset.isMultiple(of: cycle.monthsPerCycle),
            let payment = calendar.date(byAdding: .month, value: offset, to: nextRenewalAt),
            payment >= calendar.startOfDay(for: startedAt)
        else { return nil }
        return calendar.startOfDay(for: payment)
    }
}

struct PlannedPayment: Equatable, Identifiable, Sendable {
    let id: UUID
    let name: String
    let category: SpendingCategory
    let money: Money
    let date: Date
}

struct PlannedSubscription: Equatable, Sendable {
    let id: UUID
    let name: String
    let category: SpendingCategory
    let money: Money
    let schedule: RenewalSchedule
}

struct MonthlyPlan: Equatable, Sendable {
    let month: Date
    let payments: [PlannedPayment]

    init(subscriptions: [PlannedSubscription], monthOf date: Date, calendar: Calendar) {
        month = calendar.dateInterval(of: .month, for: date)?.start ?? date
        payments = subscriptions
            .compactMap { subscription in
                subscription.schedule
                    .paymentDate(inMonthOf: date, calendar: calendar)
                    .map {
                        PlannedPayment(
                            id: subscription.id,
                            name: subscription.name,
                            category: subscription.category,
                            money: subscription.money,
                            date: $0
                        )
                    }
            }
            .sorted { ($0.date, $0.name) < ($1.date, $1.name) }
    }

    func payments(on day: Date, calendar: Calendar) -> [PlannedPayment] {
        payments.filter { calendar.isDate($0.date, inSameDayAs: day) }
    }

    func totalsByCurrency() throws -> [Money] {
        try SpendingCalculator.totalsByCurrency(of: payments.map(\.money))
    }
}

enum MonthGrid {
    static func cells(monthOf date: Date, calendar: Calendar) -> [Date?] {
        guard
            let start = calendar.dateInterval(of: .month, for: date)?.start,
            let dayCount = calendar.range(of: .day, in: .month, for: date)?.count
        else { return [] }
        let weekday = calendar.component(.weekday, from: start)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        let days = (0..<dayCount).map { calendar.date(byAdding: .day, value: $0, to: start) }
        let trailing = (7 - (leading + dayCount) % 7) % 7
        return Array(repeating: nil, count: leading) + days + Array(repeating: nil, count: trailing)
    }

    static func weekdaySymbols(calendar: Calendar) -> [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let offset = calendar.firstWeekday - 1
        return Array(symbols[offset...] + symbols[..<offset])
    }
}
