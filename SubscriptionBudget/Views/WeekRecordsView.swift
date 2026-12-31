import SwiftData
import SwiftUI

struct WeekRecordsView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @State private var week: Date
    @State private var editor: ExpenseEditor?

    private let today: Date

    init(today: Date) {
        self.today = today
        _week = State(initialValue: today)
    }

    var body: some View {
        let spending = try? WeekSpending(expenses: expenses, weekOf: week, today: today, calendar: calendar)
        List {
            Section {
                PeriodPicker(date: $week, unit: .week)
                if let spending, !spending.expenses.isEmpty {
                    LabeledContent("합계", value: spending.totals.formattedList(locale: locale))
                        .font(.headline)
                } else {
                    Text("이 주에는 쓴 돈이 없어요")
                        .foregroundStyle(Color.supporting)
                }
                if let spending, !spending.differences.isEmpty {
                    WeekComparisonRow(
                        spending: spending,
                        isThisWeek: calendar.isDate(week, equalTo: today, toGranularity: .weekOfYear)
                    )
                }
            }
            if let spending {
                ForEach(ExpenseGroup.groups(of: spending.expenses, by: .daily, calendar: calendar), content: section)
            }
        }
        .navigationTitle("한 주 지출")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("지출 추가", systemImage: "plus") {
                editor = ExpenseEditor(
                    draft: ExpenseDraft(closestTo: .now, in: .weekOfYear, of: week, calendar: calendar)
                )
            }
        }
        .expenseSheet($editor)
    }

    private func section(for group: ExpenseGroup) -> some View {
        Section {
            ForEach(group.expenses) { expense in
                Button {
                    edit(expense)
                } label: {
                    ExpenseRow(expense: expense)
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text(title(of: group))
                .foregroundStyle(Color.supporting)
        }
    }

    private func title(of group: ExpenseGroup) -> String {
        guard case .day(let day) = group.kind else { return "" }
        let name = day.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
                .month().day().weekday(.wide)
        )
        let totals = try? SpendingCalculator.totalsByCurrency(of: group.expenses.map { try $0.money() })
        return [name, totals?.formattedList(locale: locale)].compactMap { $0 }.joined(separator: " ")
    }

    private func edit(_ expense: Expense) {
        guard let draft = try? ExpenseDraft(expense: expense, calendar: calendar, locale: locale) else {
            return
        }
        editor = ExpenseEditor(draft: draft, expense: expense)
    }
}
