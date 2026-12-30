import Foundation

struct UpcomingExpenses {
    let untilThisMonth: [Expense]
    let later: [Expense]

    init(_ expenses: [Expense], today: Date, calendar: Calendar) {
        let end = calendar.dateInterval(of: .month, for: today)?.end ?? .distantFuture
        var untilThisMonth: [Expense] = []
        var later: [Expense] = []
        for expense in expenses {
            if expense.spentDate(in: calendar) < end {
                untilThisMonth.append(expense)
            } else {
                later.append(expense)
            }
        }
        self.untilThisMonth = untilThisMonth
        self.later = later
    }
}
