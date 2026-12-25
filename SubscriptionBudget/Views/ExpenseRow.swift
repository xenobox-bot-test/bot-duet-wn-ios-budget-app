import SwiftUI

struct ExpenseRow: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    let expense: Expense

    var body: some View {
        ExpenseRowContent(
            title: expense.title,
            category: expense.category,
            date: expense.spentDate(in: calendar),
            amount: (try? expense.money().formatted(locale: locale)) ?? "금액 확인 필요"
        )
        .contentShape(Rectangle())
    }
}

struct ExpenseRowContent: View {
    let title: String
    let category: SpendingCategory
    let date: Date
    var showsYear = false
    let amount: String

    var body: some View {
        AdaptiveRow {
            VStack(alignment: .leading) {
                Text(title)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Text(category.displayName)
                    Text(date, format: dateStyle)
                }
                .font(.caption)
                .foregroundStyle(Color.supporting)
            }
        } trailing: {
            Text(amount)
        }
    }

    private var dateStyle: Date.FormatStyle {
        showsYear ? .dateTime.year().month().day() : .dateTime.month().day()
    }
}
