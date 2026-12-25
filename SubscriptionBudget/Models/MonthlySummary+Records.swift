import Foundation

extension MonthlySummary {
    init(
        expenses: [Expense],
        subscriptions: [RecurringSubscription],
        budgets: [CategoryBudget],
        monthOf month: Date,
        calendar: Calendar
    ) throws {
        try self.init(
            records: MonthRecords(
                expenses: expenses,
                subscriptions: subscriptions,
                monthOf: month,
                calendar: calendar
            ),
            budgets: budgets,
            monthOf: month,
            calendar: calendar
        )
    }

    init(
        records: MonthRecords,
        budgets: [CategoryBudget],
        monthOf month: Date,
        calendar: Calendar
    ) throws {
        try self.init(
            expenses: records.expenses.map {
                SpendingItem(category: $0.category, money: try $0.money())
            },
            subscriptions: records.payments.map {
                SpendingItem(category: $0.category, money: $0.money)
            },
            limits: budgets.compactMap { try $0.limit(inMonthOf: month, calendar: calendar) }
        )
    }
}
