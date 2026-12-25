import Foundation

extension MonthComparison {
    init?(
        expenses: [Expense],
        subscriptions: [RecurringSubscription],
        monthOf month: Date,
        today: Date,
        calendar: Calendar
    ) throws {
        let margin = 65.0 * 24 * 60 * 60
        let nearby = expenses.filter { abs($0.spentAt.timeIntervalSince(month)) < margin }
        try self.init(
            expenses: nearby.map { try $0.datedAmount(in: calendar) },
            subscriptions: subscriptions.filter(\.hasPayments).map { try $0.planned(in: calendar) },
            monthOf: month,
            today: today,
            calendar: calendar
        )
    }
}
