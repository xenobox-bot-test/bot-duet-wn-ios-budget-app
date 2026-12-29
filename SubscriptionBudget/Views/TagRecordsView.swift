import SwiftData
import SwiftUI

struct TagRecordsView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @State private var editor: ExpenseEditor?

    let tag: String
    let period: Range<Date>

    var body: some View {
        let found = self.found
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
        .navigationTitle(tag)
        .navigationBarTitleDisplayMode(.inline)
        .expenseSheet($editor)
    }

    private var found: [Expense] {
        expenses
            .filter { NoteTags.contains(tag, in: $0.note) && period.contains($0.spentDate(in: calendar)) }
            .sorted { $0.spentAt > $1.spentAt }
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
