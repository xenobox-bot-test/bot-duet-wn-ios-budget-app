import Foundation

struct MonthRecords {
    let expenses: [Expense]
    let payments: [PlannedPayment]

    init(
        expenses: [Expense],
        subscriptions: [RecurringSubscription],
        monthOf month: Date,
        calendar: Calendar
    ) throws {
        self.expenses = expenses.filter {
            calendar.isDate($0.spentDate(in: calendar), equalTo: month, toGranularity: .month)
        }
        payments = MonthlyPlan(
            subscriptions: try subscriptions.filter(\.hasPayments).map { try $0.planned(in: calendar) },
            monthOf: month,
            calendar: calendar
        ).payments
    }

    func expenses(in category: SpendingCategory, calendar: Calendar) -> [Expense] {
        expenses
            .filter { $0.category == category }
            .map { (expense: $0, date: $0.spentDate(in: calendar)) }
            .sorted { ($1.date, $0.expense.title) < ($0.date, $1.expense.title) }
            .map { $0.expense }
    }

    func expensesByDay(calendar: Calendar) -> [Int: [Expense]] {
        Dictionary(grouping: expenses) { calendar.component(.day, from: $0.spentDate(in: calendar)) }
    }

    func largestExpenses(calendar: Calendar, count: Int = 3) -> [Expense] {
        ExpenseGroup.groups(of: expenses, by: .largest, calendar: calendar)
            .filter { $0.expenses.count >= count }
            .flatMap { $0.expenses.prefix(count) }
    }

    func payments(in category: SpendingCategory) -> [PlannedPayment] {
        payments.filter { $0.category == category }
    }
}
