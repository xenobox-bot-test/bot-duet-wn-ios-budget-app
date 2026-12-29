import Foundation

struct YearAhead: Equatable, Sendable {
    let months: [MonthlyPlan]
    let totals: [Money]
    let costliestMonth: Date?

    init(subscriptions: [PlannedSubscription], after today: Date, calendar: Calendar) throws {
        let thisMonth = calendar.dateInterval(of: .month, for: today)?.start ?? today
        months = (1...12)
            .compactMap { calendar.date(byAdding: .month, value: $0, to: thisMonth) }
            .map { MonthlyPlan(subscriptions: subscriptions, monthOf: $0, calendar: calendar) }
        totals = try SpendingCalculator.totalsByCurrency(of: months.flatMap(\.payments).map(\.money))
        let costliest = try Self.costliest(of: months)
        costliestMonth = totals.count == 1 ? costliest : nil
    }

    private static func costliest(of months: [MonthlyPlan]) throws -> Date? {
        var costs: [(month: Date, amount: Int)] = []
        for plan in months {
            let totals = try plan.totalsByCurrency()
            costs.append((month: plan.month, amount: totals.first?.minorUnits ?? 0))
        }
        guard let highest = costs.map({ $0.amount }).max() else { return nil }
        let highestMonths = costs.filter { $0.amount == highest }
        return highestMonths.count == 1 ? highestMonths.first?.month : nil
    }
}
