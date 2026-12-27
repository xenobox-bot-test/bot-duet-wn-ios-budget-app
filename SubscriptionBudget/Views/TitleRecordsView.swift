import SwiftData
import SwiftUI

struct TitleRecordsView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @State private var editor: ExpenseEditor?

    let spending: TitleSpending
    let period: Range<Date>

    var body: some View {
        let found = found
        List {
            Section {
                AdaptiveRow {
                    Text("지출 \(found.count)건")
                } trailing: {
                    Text(total(of: found))
                }
                .font(.headline)
                .accessibilityElement(children: .combine)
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
        .navigationTitle(spending.title.trimmingCharacters(in: .whitespacesAndNewlines))
        .navigationBarTitleDisplayMode(.inline)
        .expenseSheet($editor)
    }

    private var found: [Expense] {
        expenses
            .compactMap { expense in
                (try? expense.values(in: calendar)).map { (expense: expense, values: $0) }
            }
            .filter { spending.id.matches($0.values) && period.contains($0.values.spentAt) }
            .sorted { $0.values.spentAt > $1.values.spentAt }
            .map { $0.expense }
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
