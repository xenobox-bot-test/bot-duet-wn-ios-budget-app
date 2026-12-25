import SwiftUI

struct ExpenseRow: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    let expense: Expense

    var body: some View {
        AdaptiveRow {
            VStack(alignment: .leading) {
                Text(expense.title)
                HStack {
                    Text(expense.category.displayName)
                    Text(expense.spentDate(in: calendar), format: .dateTime.month().day())
                }
                .font(.caption)
                .foregroundStyle(Color.supporting)
            }
        } trailing: {
            Text((try? expense.money().formatted(locale: locale)) ?? "금액 확인 필요")
        }
        .contentShape(Rectangle())
    }
}
