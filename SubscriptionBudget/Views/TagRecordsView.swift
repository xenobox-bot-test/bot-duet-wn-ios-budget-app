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
        let summary = try? TagSummary(expenses: found.map { try $0.values(in: calendar) }, calendar: calendar)
        List {
            Section {
                LabeledContent("지출 \(found.count)건", value: total(of: found))
                    .font(.headline)
                if let summary, summary.dayCount > 1 {
                    Text(sentence(for: summary))
                        .font(.subheadline)
                        .foregroundStyle(Color.supporting)
                }
            }
            if let summary, summary.categories.count > 1 {
                Section {
                    ForEach(summary.categories) { item in
                        AdaptiveRow {
                            HStack {
                                CategoryIcon(category: item.category)
                                Text(item.category.displayName)
                            }
                        } trailing: {
                            Text(item.totals.formattedList(locale: locale))
                        }
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text("분류별")
                        .foregroundStyle(Color.supporting)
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
        .navigationTitle(tag)
        .navigationBarTitleDisplayMode(.inline)
        .expenseSheet($editor)
    }

    private var found: [Expense] {
        expenses
            .filter { NoteTags.contains(tag, in: $0.note) && period.contains($0.spentDate(in: calendar)) }
            .sorted { $0.spentAt > $1.spentAt }
    }

    private func sentence(for summary: TagSummary) -> String {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month().day()
        let days = "\(summary.firstDay.formatted(style)) ~ \(summary.lastDay.formatted(style))"
        guard !summary.dailyAverage.isEmpty else { return days }
        let average = summary.dailyAverage.formattedList(locale: locale)
        return "\(days), \(summary.dayCount)일 동안 하루 평균 \(average)"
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
