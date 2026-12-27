import Foundation

struct MonthForecast: Equatable, Sendable {
    static let minimumDays = 7

    let totals: [Money]

    init?(
        expenses: [DatedAmount],
        payments: [Money],
        monthOf month: Date,
        today: Date,
        calendar: Calendar
    ) throws {
        guard
            let interval = calendar.dateInterval(of: .month, for: month),
            interval.start <= today, today < interval.end,
            let endOfToday = calendar.dateInterval(of: .day, for: today)?.end,
            let dayCount = calendar.range(of: .day, in: .month, for: month)?.count
        else { return nil }
        let elapsed = calendar.component(.day, from: today)
        let spent = try SpendingCalculator.totalsByCurrency(
            of: expenses.filter { $0.date >= interval.start && $0.date < endOfToday }.map(\.money)
        )
        guard elapsed >= Self.minimumDays, elapsed < dayCount, !spent.isEmpty else { return nil }
        var expected: [Money] = []
        for money in spent {
            let (product, overflow) = money.minorUnits.multipliedReportingOverflow(by: dayCount)
            guard !overflow else { return nil }
            expected.append(Money(minorUnits: product / elapsed, currency: money.currency))
        }
        totals = try SpendingCalculator.totalsByCurrency(of: expected + payments)
    }

    func excess(over budget: BudgetStatus) -> Money? {
        guard
            budget.level != .exceeded,
            let total = totals.first(where: { $0.currency == budget.limit.currency }),
            total.minorUnits > budget.limit.minorUnits
        else { return nil }
        return Money(minorUnits: total.minorUnits - budget.limit.minorUnits, currency: total.currency)
    }
}
