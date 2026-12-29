import SwiftData
import SwiftUI

struct YearCategoryView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @Query private var subscriptions: [RecurringSubscription]

    let category: SpendingCategory
    let year: Date
    let today: Date

    var body: some View {
        List {
            if let summary, !summary.totals.isEmpty {
                Section {
                    LabeledContent("합계", value: summary.totals.formattedList(locale: locale))
                        .font(.headline)
                    if let average = summary.average {
                        LabeledContent(
                            "한 달 평균 (\(average.monthCount)달)",
                            value: average.totals.formattedList(locale: locale)
                        )
                    }
                }
                Section {
                    ForEach(summary.months.filter { !$0.totals.isEmpty }) { month in
                        NavigationLink {
                            CategoryRecordsView(category: category, month: month.start, today: today)
                        } label: {
                            LabeledContent(
                                month.start.formatted(style.month()),
                                value: month.totals.formattedList(locale: locale)
                            )
                        }
                    }
                } header: {
                    Text("월별")
                        .foregroundStyle(Color.supporting)
                }
            } else {
                Text("이 해에는 기록이 없어요")
                    .foregroundStyle(Color.supporting)
            }
        }
        .navigationTitle("\(year.formatted(style.year())) \(category.displayName)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var summary: YearSummary? {
        try? YearSummary(
            expenses: expenses,
            subscriptions: subscriptions,
            category: category,
            yearOf: year,
            today: today,
            calendar: calendar
        )
    }

    private var style: Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
    }
}
