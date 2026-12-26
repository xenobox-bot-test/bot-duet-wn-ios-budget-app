import Foundation

extension MonthComparison {
    init?(
        expenses: [Expense],
        subscriptions: [RecurringSubscription],
        category: SpendingCategory? = nil,
        monthOf month: Date,
        today: Date,
        calendar: Calendar
    ) throws {
        let margin = 65.0 * 24 * 60 * 60
        let nearby = expenses.filter {
            abs($0.spentAt.timeIntervalSince(month)) < margin
                && (category == nil || $0.category == category)
        }
        try self.init(
            expenses: nearby.map { try $0.datedAmount(in: calendar) },
            subscriptions: subscriptions.filter(\.hasPayments).map { try $0.planned(in: calendar) },
            category: category,
            monthOf: month,
            today: today,
            calendar: calendar
        )
    }
}
