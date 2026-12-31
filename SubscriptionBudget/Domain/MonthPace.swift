import Foundation

struct MonthPace: Equatable, Sendable {
    struct Series: Equatable, Identifiable, Sendable {
        let currency: Currency
        let current: [Money]
        let previous: [Money]

        var id: Currency { currency }

        func current(through day: Int) -> Money {
            Self.amount(in: current, through: day, currency)
        }

        func previous(through day: Int) -> Money {
            Self.amount(in: previous, through: day, currency)
        }

        private static func amount(in amounts: [Money], through day: Int, _ currency: Currency) -> Money {
            guard let last = amounts.indices.last, day > 0 else { return .zero(currency) }
            return amounts[min(day - 1, last)]
        }
    }

    let month: Date
    let previousMonth: Date
    let dayCount: Int
    let series: [Series]

    init?(
        expenses: [DatedAmount],
        subscriptions: [PlannedSubscription],
        category: SpendingCategory? = nil,
        monthOf date: Date,
        today: Date,
        calendar: Calendar
    ) throws {
        guard
            let month = calendar.dateInterval(of: .month, for: date),
            let previousStart = calendar.date(byAdding: .month, value: -1, to: month.start),
            let previous = calendar.dateInterval(of: .month, for: previousStart),
            let tomorrow = calendar.dateInterval(of: .day, for: today)?.end,
            month.start < tomorrow
        else { return nil }

        func amountsByDay(in month: DateInterval, before end: Date) -> [[Money]] {
            let payments = MonthlyPlan(subscriptions: subscriptions, monthOf: month.start, calendar: calendar)
                .payments
                .filter { category == nil || $0.category == category }
                .map { DatedAmount(money: $0.money, date: $0.date) }
            let spent = Dictionary(
                grouping: (expenses + payments).filter {
                    month.start <= $0.date && $0.date < min(month.end, end)
                }
            ) { calendar.component(.day, from: $0.date) }
            let lastMoment = min(month.end, end).addingTimeInterval(-1)
            return (1...calendar.component(.day, from: lastMoment)).map { day in
                (spent[day] ?? []).map(\.money)
            }
        }

        let current = amountsByDay(in: month, before: tomorrow)
        let before = amountsByDay(in: previous, before: previous.end)
        self.month = month.start
        previousMonth = previous.start
        dayCount = current.count
        series = try Currency.allCases.compactMap { currency in
            let series = Series(
                currency: currency,
                current: try Self.running(current, in: currency),
                previous: try Self.running(before, in: currency)
            )
            let totals = [series.current.last, series.previous.last]
            return totals.contains { ($0?.minorUnits ?? 0) != 0 } ? series : nil
        }
    }

    private static func running(_ days: [[Money]], in currency: Currency) throws -> [Money] {
        var total = Money.zero(currency)
        return try days.map { amounts in
            for money in amounts where money.currency == currency {
                total = try total.adding(money)
            }
            return total
        }
    }
}
