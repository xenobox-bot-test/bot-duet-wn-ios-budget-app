import Foundation

extension MonthlySummary {
    init(
        expenses: [Expense],
        subscriptions: [RecurringSubscription],
        budgets: [CategoryBudget],
        monthOf month: Date,
        calendar: Calendar
    ) throws {
        let plan = MonthlyPlan(
            subscriptions: try subscriptions.filter(\.hasPayments).map { try $0.planned(in: calendar) },
            monthOf: month,
            calendar: calendar
        )
        let monthlyExpenses = expenses.filter {
            calendar.isDate($0.spentDate(in: calendar), equalTo: month, toGranularity: .month)
        }
        try self.init(
            expenses: monthlyExpenses.map {
                SpendingItem(category: $0.category, money: try $0.money())
            },
            subscriptions: plan.payments.map {
                SpendingItem(category: $0.category, money: $0.money)
            },
            limits: budgets.compactMap { try $0.limit(inMonthOf: month, calendar: calendar) }
        )
    }
}
