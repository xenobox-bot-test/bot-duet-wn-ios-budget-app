import Foundation

extension SpendingTrend {
    init(
        expenses: [Expense],
        subscriptions: [RecurringSubscription],
        category: SpendingCategory? = nil,
        endingAt date: Date,
        calendar: Calendar
    ) throws {
        try self.init(
            expenses: expenses
                .filter { category == nil || $0.category == category }
                .map { try $0.datedAmount(in: calendar) },
            subscriptions: subscriptions.filter(\.hasPayments).map { try $0.planned(in: calendar) },
            category: category,
            endingAt: date,
            calendar: calendar
        )
    }
}
