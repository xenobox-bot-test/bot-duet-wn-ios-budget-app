import Foundation

struct DailyAllowance: Equatable, Sendable {
    let money: Money
    let days: Int

    init?(budget: BudgetStatus, monthOf month: Date, today: Date, calendar: Calendar) {
        guard
            budget.level != .exceeded,
            let interval = calendar.dateInterval(of: .month, for: month),
            interval.start <= today, today < interval.end,
            let days = calendar.dateComponents(
                [.day], from: calendar.startOfDay(for: today), to: interval.end
            ).day,
            days > 0
        else { return nil }
        let amount = budget.difference.minorUnits / days
        guard amount > 0 else { return nil }
        money = Money(minorUnits: amount, currency: budget.limit.currency)
        self.days = days
    }
}
