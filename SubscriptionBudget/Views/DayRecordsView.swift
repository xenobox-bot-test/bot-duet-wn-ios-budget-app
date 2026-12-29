import SwiftData
import SwiftUI

struct DayRecordsView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @State private var editor: ExpenseEditor?

    let day: Date

    var body: some View {
        let spent = expenses.spent(on: day, calendar: calendar).sorted { $0.spentAt > $1.spentAt }
        List {
            Section {
                if spent.isEmpty {
                    Text("오늘은 아직 쓴 돈이 없어요")
                        .foregroundStyle(Color.supporting)
                } else if let spending = try? DaySpending(expenses: spent, on: day, calendar: calendar) {
                    LabeledContent("합계", value: spending.totals.formattedList(locale: locale))
                        .font(.headline)
                }
                ForEach(spent) { expense in
                    Button {
                        edit(expense)
                    } label: {
                        ExpenseRow(expense: expense)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text(day, format: .dateTime.month().day().weekday())
                    .foregroundStyle(Color.supporting)
            }
        }
        .navigationTitle("오늘 쓴 돈")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("지출 추가", systemImage: "plus") {
                editor = ExpenseEditor(draft: ExpenseDraft(today: .now))
            }
        }
        .expenseSheet($editor)
    }

    private func edit(_ expense: Expense) {
        guard let draft = try? ExpenseDraft(expense: expense, calendar: calendar, locale: locale) else {
            return
        }
        editor = ExpenseEditor(draft: draft, expense: expense)
    }
}
