import Foundation

struct SpendingTrend: Equatable, Sendable {
    struct Month: Equatable, Identifiable, Sendable {
        let start: Date
        let expenseTotals: [Money]
        let subscriptionTotals: [Money]

        var id: Date { start }

        func expenses(in currency: Currency) -> Money {
            expenseTotals.first { $0.currency == currency } ?? .zero(currency)
        }

        func subscriptions(in currency: Currency) -> Money {
            subscriptionTotals.first { $0.currency == currency } ?? .zero(currency)
        }
    }

    let months: [Month]

    init(
        expenses: [DatedAmount],
        subscriptions: [PlannedSubscription],
        category: SpendingCategory? = nil,
        endingAt date: Date,
        monthCount: Int = 6,
        calendar: Calendar
    ) throws {
        var amounts: [Int: [Money]] = [:]
        for expense in expenses {
            amounts[MonthIndex.of(expense.date, calendar: calendar), default: []].append(expense.money)
        }
        let last = calendar.dateInterval(of: .month, for: date)?.start ?? date
        months = try (0..<monthCount).reversed().compactMap { distance in
            guard let start = calendar.date(byAdding: .month, value: -distance, to: last) else {
                return nil
            }
            let plan = MonthlyPlan(subscriptions: subscriptions, monthOf: start, calendar: calendar)
            return Month(
                start: start,
                expenseTotals: try SpendingCalculator.totalsByCurrency(
                    of: amounts[MonthIndex.of(start, calendar: calendar)] ?? []
                ),
                subscriptionTotals: try SpendingCalculator.totalsByCurrency(
                    of: plan.payments
                        .filter { category == nil || $0.category == category }
                        .map(\.money)
                )
            )
        }
    }

    var hasSeveralMonths: Bool {
        months.filter { !$0.expenseTotals.isEmpty || !$0.subscriptionTotals.isEmpty }.count > 1
    }

    var currencies: [Currency] {
        let used = Set(
            months.flatMap { $0.expenseTotals + $0.subscriptionTotals }
                .filter { $0.minorUnits != 0 }
                .map(\.currency)
        )
        return Currency.allCases.filter(used.contains)
    }
}
