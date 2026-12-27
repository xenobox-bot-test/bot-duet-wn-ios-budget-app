import Foundation

extension MonthForecast {
    init?(
        records: MonthRecords,
        category: SpendingCategory? = nil,
        monthOf month: Date,
        today: Date,
        calendar: Calendar
    ) throws {
        try self.init(
            expenses: records.expenses
                .filter { category == nil || $0.category == category }
                .map { try $0.datedAmount(in: calendar) },
            payments: records.payments
                .filter { category == nil || $0.category == category }
                .map(\.money),
            monthOf: month,
            today: today,
            calendar: calendar
        )
    }
}
