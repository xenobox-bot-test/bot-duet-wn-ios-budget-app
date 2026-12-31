import SwiftData
import SwiftUI

struct DayRecordsView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @State private var day: Date
    @State private var editor: ExpenseEditor?

    init(day: Date) {
        _day = State(initialValue: day)
    }

    var body: some View {
        let spent = expenses.spent(on: day, calendar: calendar).sorted { $0.spentAt > $1.spentAt }
        List {
            Section {
                PeriodPicker(date: $day, unit: .day)
                if spent.isEmpty {
                    Text(isToday ? "오늘은 아직 쓴 돈이 없어요" : "이 날에는 쓴 돈이 없어요")
                        .foregroundStyle(Color.supporting)
                } else if let spending = try? DaySpending(expenses: spent, on: day, calendar: calendar) {
                    LabeledContent("합계", value: spending.totals.formattedList(locale: locale))
                        .font(.headline)
                }
                if let average {
                    Text("앞선 \(average.days)일 하루 평균 \(average.totals.formattedList(locale: locale))")
                        .font(.subheadline)
                        .foregroundStyle(Color.supporting)
                }
                ForEach(spent) { expense in
                    Button {
                        edit(expense)
                    } label: {
                        ExpenseRow(expense: expense)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle(isToday ? "오늘 쓴 돈" : "하루 지출")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("지출 추가", systemImage: "plus") {
                editor = ExpenseEditor(draft: ExpenseDraft(today: isToday ? .now : day))
            }
        }
        .expenseSheet($editor)
    }

    private var average: DailyAverage? {
        guard let amounts = try? expenses.map({ try $0.datedAmount(in: calendar) }) else { return nil }
        return DailyAverage(expenses: amounts, before: day, calendar: calendar)
    }

    private var isToday: Bool {
        calendar.isDate(day, inSameDayAs: .now)
    }

    private func edit(_ expense: Expense) {
        guard let draft = try? ExpenseDraft(expense: expense, calendar: calendar, locale: locale) else {
            return
        }
        editor = ExpenseEditor(draft: draft, expense: expense)
    }
}
