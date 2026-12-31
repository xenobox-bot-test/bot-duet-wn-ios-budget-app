import SwiftData
import SwiftUI

struct TitleRecordsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @State private var editor: ExpenseEditor?
    @State private var isRenaming = false
    @State private var newTitle = ""
    @State private var errorMessage: String?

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
                if let average = average(of: found) {
                    Text(average)
                        .font(.subheadline)
                        .foregroundStyle(Color.supporting)
                }
                if let latest = found.first, period.contains(.now) {
                    Button("오늘 다시 기록", systemImage: "plus.square.on.square") {
                        recordAgain(latest)
                    }
                }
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
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("이름 바꾸기") {
                    newTitle = title
                    isRenaming = true
                }
                .disabled(found.isEmpty)
            }
        }
        .expenseSheet($editor)
        .alert("이름 바꾸기", isPresented: $isRenaming) {
            TextField("새 이름", text: $newTitle)
            Button("취소", role: .cancel) {}
            Button("바꾸기") { rename(found) }
        } message: {
            Text("여기 있는 지출 \(found.count)건의 내용을 바꿔요. 이미 쓰는 이름이면 그 지출과 함께 묶여요.")
        }
        .alert(
            errorMessage ?? "",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {
            Button("확인", role: .cancel) {}
        }
    }

    private var title: String {
        spending.title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func rename(_ expenses: [Expense]) {
        do {
            try ExpenseStore(context: modelContext).rename(expenses, to: newTitle)
            dismiss()
        } catch let error as ExpenseDraftError {
            errorMessage = error.message
        } catch {
            errorMessage = "이름을 바꾸지 못했어요"
        }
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

    private func average(of expenses: [Expense]) -> String? {
        guard let amounts = try? expenses.map({ try $0.datedAmount(in: calendar) }) else { return nil }
        return FoundSpending(expenses: amounts, today: .now, calendar: calendar)?.sentence(locale: locale)
    }

    private func recordAgain(_ expense: Expense) {
        guard let draft = try? ExpenseDraft(expense: expense, calendar: calendar, locale: locale) else {
            errorMessage = "이 지출을 다시 기록할 수 없어요"
            return
        }
        editor = ExpenseEditor(draft: draft.repeated(on: .now, named: title))
    }

    private func edit(_ expense: Expense) {
        guard let draft = try? ExpenseDraft(expense: expense, calendar: calendar, locale: locale) else {
            return
        }
        editor = ExpenseEditor(draft: draft, expense: expense)
    }
}
