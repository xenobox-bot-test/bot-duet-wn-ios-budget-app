import SwiftData
import SwiftUI

struct TagRecordsView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @State private var editor: ExpenseEditor?
    @State private var people = AmountShare.people.lowerBound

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
            if let split = self.split(of: found, summary) {
                Section {
                    Stepper("\(people)명이 나눠 내기", value: $people, in: AmountShare.people)
                    LabeledContent("한 사람 몫", value: split.shares.formattedList(locale: locale))
                    ShareLink(item: split.text(categoryName: \.displayName, locale: locale)) {
                        Label("나눠 낼 금액 알려 주기", systemImage: "square.and.arrow.up")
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
        .navigationTitle(tag)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("지출 추가", systemImage: "plus") {
                editor = ExpenseEditor(
                    draft: ExpenseDraft(tag: tag, today: .now, in: period, lastDay: summary?.lastDay)
                )
            }
        }
        .expenseSheet($editor)
    }

    private var found: [Expense] {
        expenses
            .filter { NoteTags.contains(tag, in: $0.note) && period.contains($0.spentDate(in: calendar)) }
            .sorted { $0.spentAt > $1.spentAt }
    }

    private func split(of expenses: [Expense], _ summary: TagSummary?) -> TagSplit? {
        guard
            let summary,
            let totals = try? SpendingCalculator.totalsByCurrency(of: expenses.map { try $0.money() }),
            totals.contains(where: { $0.minorUnits > 0 })
        else { return nil }
        return TagSplit(
            tag: tag,
            days: days(of: summary),
            totals: totals,
            categories: summary.categories,
            people: people
        )
    }

    private func days(of summary: TagSummary) -> String {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month().day()
        let first = summary.firstDay.formatted(style)
        return summary.dayCount > 1 ? "\(first) ~ \(summary.lastDay.formatted(style))" : first
    }

    private func sentence(for summary: TagSummary) -> String {
        let days = self.days(of: summary)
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
