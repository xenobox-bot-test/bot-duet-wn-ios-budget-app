import Foundation

extension YearSummary {
    init(
        expenses: [Expense],
        subscriptions: [RecurringSubscription],
        category: SpendingCategory? = nil,
        yearOf date: Date,
        today: Date,
        calendar: Calendar
    ) throws {
        try self.init(
            expenses: expenses.map { try $0.datedItem(in: calendar) },
            subscriptions: subscriptions.filter(\.hasPayments).map { try $0.planned(in: calendar) },
            category: category,
            yearOf: date,
            today: today,
            calendar: calendar
        )
    }
}

extension YearComparison {
    init?(
        expenses: [Expense],
        subscriptions: [RecurringSubscription],
        yearOf date: Date,
        today: Date,
        calendar: Calendar
    ) throws {
        try self.init(
            expenses: expenses.map { try $0.datedItem(in: calendar) },
            subscriptions: subscriptions.filter(\.hasPayments).map { try $0.planned(in: calendar) },
            yearOf: date,
            today: today,
            calendar: calendar
        )
    }
}

private extension Expense {
    func datedItem(in calendar: Calendar) throws -> DatedItem {
        DatedItem(
            date: spentDate(in: calendar),
            item: SpendingItem(category: category, money: try money())
        )
    }
}
