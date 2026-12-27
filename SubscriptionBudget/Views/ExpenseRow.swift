import SwiftUI

struct ExpenseRow: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    let expense: Expense
    var showsYear = false

    var body: some View {
        ExpenseRowContent(
            title: expense.title,
            category: expense.category,
            date: expense.spentDate(in: calendar),
            showsYear: showsYear,
            amount: (try? expense.money().formatted(locale: locale)) ?? "금액 확인 필요",
            note: expense.note
        )
        .contentShape(Rectangle())
    }
}

struct ExpenseRowContent: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: String
    let category: SpendingCategory
    let date: Date
    var showsYear = false
    let amount: String
    var note = ""

    var body: some View {
        AdaptiveRow {
            CategoryIcon(category: category)
            VStack(alignment: .leading) {
                Text(title)
                HStack {
                    Text(category.displayName)
                    Text(date, format: dateStyle)
                }
                .font(.caption)
                .foregroundStyle(Color.supporting)
                if !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(Color.supporting)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                }
            }
        } trailing: {
            Text(amount)
        }
    }

    private var dateStyle: Date.FormatStyle {
        showsYear ? .dateTime.year().month().day() : .dateTime.month().day()
    }
}
