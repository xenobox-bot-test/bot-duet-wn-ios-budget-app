import SwiftData
import SwiftUI

struct WeekdayRecordsView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @State private var editor: ExpenseEditor?

    let weekday: Int
    let period: Range<Date>

    var body: some View {
        let found = expenses.spent(onWeekday: weekday, in: period, calendar: calendar)
        List {
            Section {
                LabeledContent("지출 \(found.count)건", value: total(of: found))
                    .font(.headline)
            }
            Section {
                ForEach(found) { expense in
                    Button {
                        edit(expense)
                    } label: {
                        ExpenseRow(expense: expense)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle("\(calendar.weekdayName(weekday, locale: locale))에 쓴 돈")
        .navigationBarTitleDisplayMode(.inline)
        .expenseSheet($editor)
    }

    private func total(of expenses: [Expense]) -> String {
        let totals = try? SpendingCalculator.totalsByCurrency(of: expenses.map { try $0.money() })
        return totals?.formattedList(locale: locale) ?? "합계 확인 필요"
    }

    private func edit(_ expense: Expense) {
        guard let draft = try? ExpenseDraft(expense: expense, calendar: calendar, locale: locale) else {
            return
        }
        editor = ExpenseEditor(draft: draft, expense: expense)
    }
}
