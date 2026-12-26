import Foundation

struct DatedItem: Equatable, Sendable {
    let date: Date
    let item: SpendingItem
}

struct YearSummary: Equatable, Sendable {
    struct Month: Equatable, Identifiable, Sendable {
        let start: Date
        let totals: [Money]

        var id: Date { start }
    }

    struct Average: Equatable, Sendable {
        let monthCount: Int
        let totals: [Money]
    }

    let totals: [Money]
    let expenseTotals: [Money]
    let subscriptionTotals: [Money]
    let months: [Month]
    let categories: [CategorySummary]
    let average: Average?

    init(
        expenses: [DatedItem],
        subscriptions: [PlannedSubscription],
        yearOf date: Date,
        today: Date,
        calendar: Calendar
    ) throws {
        let year = calendar.dateInterval(of: .year, for: date) ?? DateInterval(start: date, duration: 0)
        let endOfToday = calendar.dateInterval(of: .day, for: today)?.end ?? today
        let end = min(year.end, endOfToday)
        let starts = (0..<13)
            .compactMap { calendar.date(byAdding: .month, value: $0, to: year.start) }
            .filter { $0 < end }
        let spent = expenses.filter { $0.date >= year.start && $0.date < end }
        let paid = starts
            .flatMap { MonthlyPlan(subscriptions: subscriptions, monthOf: $0, calendar: calendar).payments }
            .filter { $0.date < end }
            .map { DatedItem(date: $0.date, item: SpendingItem(category: $0.category, money: $0.money)) }
        let summary = try MonthlySummary(
            expenses: spent.map(\.item), subscriptions: paid.map(\.item), limits: []
        )
        let amounts = Dictionary(grouping: spent + paid) { MonthIndex.of($0.date, calendar: calendar) }
        totals = summary.totals
        expenseTotals = summary.expenseTotals
        subscriptionTotals = summary.subscriptionTotals
        categories = summary.categories
        let months = try starts.map { start in
            let items = amounts[MonthIndex.of(start, calendar: calendar)] ?? []
            return Month(
                start: start,
                totals: try SpendingCalculator.totalsByCurrency(of: items.map(\.item.money))
            )
        }
        self.months = months
        average = try Self.average(
            of: months.filter { month in
                calendar.dateInterval(of: .month, for: month.start).map { $0.end <= end } ?? false
            }
        )
    }

    private static func average(of finished: [Month]) throws -> Average? {
        let recorded = finished.drop { $0.totals.isEmpty }
        guard recorded.count > 1 else { return nil }
        let totals = try SpendingCalculator.totalsByCurrency(of: recorded.flatMap(\.totals))
        return Average(
            monthCount: recorded.count,
            totals: totals.map {
                Money(minorUnits: $0.minorUnits / recorded.count, currency: $0.currency)
            }
        )
    }

    func share(of month: Month) -> Double? {
        guard totals.count == 1, let largest = months.compactMap(\.totals.first?.minorUnits).max(), largest > 0
        else { return nil }
        return Double(month.totals.first?.minorUnits ?? 0) / Double(largest)
    }
}
