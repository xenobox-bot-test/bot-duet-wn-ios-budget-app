import Foundation

struct PlannedPayment: Equatable, Identifiable, Sendable {
    let id: UUID
    let name: String
    let category: SpendingCategory
    let money: Money
    let date: Date
}

struct PlannedTerms: Equatable, Sendable {
    let money: Money
    let schedule: RenewalSchedule
    let endsBeforeMonth: Int
}

struct PlannedSubscription: Equatable, Sendable {
    let id: UUID
    let name: String
    let category: SpendingCategory
    let money: Money
    let schedule: RenewalSchedule
    var pastTerms: [PlannedTerms] = []
    var pastCategories: [PastCategory] = []

    func payment(inMonthOf date: Date, calendar: Calendar) -> PlannedPayment? {
        let month = MonthIndex.of(date, calendar: calendar)
        let past = pastTerms.first { month < $0.endsBeforeMonth }
        let pastCategory = pastCategories.first { month < $0.endsBeforeMonth }?.category
        return (past?.schedule ?? schedule)
            .paymentDate(inMonthOf: date, calendar: calendar)
            .map {
                PlannedPayment(
                    id: id,
                    name: name,
                    category: pastCategory ?? category,
                    money: past?.money ?? money,
                    date: $0
                )
            }
    }
}

struct MonthlyPlan: Equatable, Sendable {
    let month: Date
    let payments: [PlannedPayment]

    init(subscriptions: [PlannedSubscription], monthOf date: Date, calendar: Calendar) {
        month = calendar.dateInterval(of: .month, for: date)?.start ?? date
        payments = subscriptions
            .compactMap { $0.payment(inMonthOf: date, calendar: calendar) }
            .sorted { ($0.date, $0.name) < ($1.date, $1.name) }
    }

    func payments(on day: Date, calendar: Calendar) -> [PlannedPayment] {
        payments.filter { calendar.isDate($0.date, inSameDayAs: day) }
    }

    func remainingPayments(from today: Date, calendar: Calendar) -> [PlannedPayment]? {
        guard calendar.isDate(month, equalTo: today, toGranularity: .month) else { return nil }
        let start = calendar.startOfDay(for: today)
        return payments.filter { $0.date >= start }
    }

    func pastPayments(before today: Date, calendar: Calendar) -> [PlannedPayment] {
        guard calendar.isDate(month, equalTo: today, toGranularity: .month) else { return [] }
        let start = calendar.startOfDay(for: today)
        return payments.filter { $0.date < start }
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
