import Foundation

struct YearSaving: Equatable, Sendable {
    struct Month: Equatable, Identifiable, Sendable {
        let start: Date
        let balance: IncomeBalance

        var id: Date { start }
    }

    let months: [Month]
    let balance: IncomeBalance
    let monthsWithoutRates: Int

    init?(
        months recorded: [YearSummary.Month],
        income: MonthlyIncome,
        rates: WonRates,
        today: Date,
        calendar: Calendar
    ) {
        let startOfToday = calendar.startOfDay(for: today)
        let finished = recorded.filter { month in
            guard let interval = calendar.dateInterval(of: .month, for: month.start) else { return false }
            return interval.end <= startOfToday && !month.totals.isEmpty
        }
        var counted: [Month] = []
        var earned = 0
        var spent = 0
        var monthsWithoutRates = 0
        for month in finished {
            guard let income = income.money(inMonthOf: month.start, calendar: calendar) else { continue }
            guard let cost = rates.total(of: month.totals) else {
                monthsWithoutRates += 1
                continue
            }
            guard let balance = IncomeBalance(income: income, spent: cost) else { continue }
            counted.append(Month(start: month.start, balance: balance))
            earned += income.minorUnits
            spent += cost.minorUnits
        }
        guard
            let balance = IncomeBalance(
                income: Money(minorUnits: earned, currency: .krw),
                spent: Money(minorUnits: spent, currency: .krw)
            )
        else { return nil }
        months = counted
        self.balance = balance
        self.monthsWithoutRates = monthsWithoutRates
    }
}
