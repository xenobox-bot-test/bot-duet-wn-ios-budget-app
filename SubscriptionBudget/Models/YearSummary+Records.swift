import Foundation

extension YearSummary {
    init(
        expenses: [Expense],
        subscriptions: [RecurringSubscription],
        yearOf date: Date,
        today: Date,
        calendar: Calendar
    ) throws {
        try self.init(
            expenses: expenses.map {
                DatedItem(
                    date: $0.spentDate(in: calendar),
                    item: SpendingItem(category: $0.category, money: try $0.money())
                )
            },
            subscriptions: subscriptions.filter(\.hasPayments).map { try $0.planned(in: calendar) },
            yearOf: date,
            today: today,
            calendar: calendar
        )
    }
}
