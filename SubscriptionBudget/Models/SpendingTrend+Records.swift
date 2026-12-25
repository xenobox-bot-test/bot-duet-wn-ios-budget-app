import Foundation

extension SpendingTrend {
    init(
        expenses: [Expense],
        subscriptions: [RecurringSubscription],
        endingAt date: Date,
        calendar: Calendar
    ) throws {
        try self.init(
            expenses: expenses.map { try $0.datedAmount(in: calendar) },
            subscriptions: subscriptions.filter(\.hasPayments).map { try $0.planned(in: calendar) },
            endingAt: date,
            calendar: calendar
        )
    }
}
