import SwiftData
import SwiftUI

struct YearSummaryView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Query private var expenses: [Expense]
    @Query private var subscriptions: [RecurringSubscription]
    @State private var year: Date
    @State private var editor: ExpenseEditor?
    @Binding private var month: Date

    private let today: Date

    init(month: Binding<Date>, today: Date) {
        _month = month
        _year = State(initialValue: month.wrappedValue)
        self.today = today
    }

    var body: some View {
        List {
            Section {
                PeriodPicker(date: $year, unit: .year)
            }
            switch summary {
            case .success(let summary) where summary.totals.isEmpty:
                Text("이 해에는 기록이 없어요")
                    .foregroundStyle(Color.supporting)
            case .success(let summary):
                content(for: summary)
            case .failure:
                Text("요약을 계산할 수 없어요")
                    .foregroundStyle(Color.warning)
            }
        }
        .navigationTitle("1년 요약")
        .navigationBarTitleDisplayMode(.inline)
        .expenseSheet($editor)
    }

    private var summary: Result<YearSummary, Error> {
        Result {
            try YearSummary(
                expenses: expenses,
                subscriptions: subscriptions,
                yearOf: year,
                today: today,
                calendar: calendar
            )
        }
    }

    private var comparison: YearComparison? {
        try? YearComparison(
            expenses: expenses,
            subscriptions: subscriptions,
            yearOf: year,
            today: today,
            calendar: calendar
        )
    }

    @ViewBuilder
    private func content(for summary: YearSummary) -> some View {
        Section {
            row("전체", summary.totals)
                .font(.headline)
            if let comparison {
                YearComparisonRow(comparison: comparison)
            }
            row("지출", summary.expenseTotals)
            row("구독 결제", summary.subscriptionTotals)
            if let average = summary.average {
                row("한 달 평균 (\(average.monthCount)달)", average.totals)
            }
            YearSavingRow(months: summary.months, today: today)
            if let spentPeriod, !summary.expenseTotals.isEmpty {
                NavigationLink {
                    WeekdaySpendingView(period: spentPeriod)
                } label: {
                    if let weekday = summary.busiestWeekday {
                        let name = calendar.weekdayName(weekday.number, locale: locale)
                        row("가장 많이 쓴 요일 (\(name))", [weekday.money])
                    } else {
                        Text("요일마다 쓴 돈 보기")
                    }
                }
            }
            if let message = message(for: summary) {
                ShareLink(item: message) {
                    Label("1년 요약 보내기", systemImage: "square.and.arrow.up")
                }
            }
            let table = file(of: summary)
            ShareLink(item: table, preview: SharePreview(table.name)) {
                Label("달마다 나눈 표로 내보내기", systemImage: "tablecells")
            }
        } header: {
            Text("합계")
                .foregroundStyle(Color.supporting)
        } footer: {
            if calendar.isDate(year, equalTo: today, toGranularity: .year) {
                Text(
                    summary.average == nil
                        ? "오늘까지 쓴 돈만 더했어요."
                        : "오늘까지 쓴 돈만 더했어요. 한 달 평균에서는 이번 달을 뺐어요."
                )
                    .foregroundStyle(Color.supporting)
            }
        }
        Section {
            ForEach(summary.categories.largestFirst()) { summary in
                NavigationLink {
                    YearCategoryView(category: summary.category, year: year, today: today)
                } label: {
                    row(summary.category.displayName, summary.totals)
                }
            }
        } header: {
            Text("카테고리")
                .foregroundStyle(Color.supporting)
        }
        let rises = priceRises
        if !rises.isEmpty {
            Section {
                ForEach(rises) { rise in
                    LabeledContent {
                        Text(rise.price.formatted(locale: locale))
                    } label: {
                        Text(rise.name)
                        Text("\(rise.increase.formatted(locale: locale)) 올랐어요")
                    }
                }
            } header: {
                Text("구독료가 오른 구독")
                    .foregroundStyle(Color.supporting)
            }
        }
        let repeated = repeatedTitles
        if let spentPeriod, !repeated.isEmpty {
            Section {
                ForEach(repeated) { spending in
                    NavigationLink {
                        TitleRecordsView(spending: spending, period: spentPeriod)
                    } label: {
                        AdaptiveRow {
                            Text("\(spending.title) \(spending.count)번")
                        } trailing: {
                            Text(spending.money.formatted(locale: locale))
                        }
                    }
                }
            } header: {
                Text("여러 번 쓴 지출")
                    .foregroundStyle(Color.supporting)
            }
        }
        let tags = tagTotals
        if let spentPeriod, !tags.isEmpty {
            Section {
                ForEach(tags) { spending in
                    NavigationLink {
                        TagRecordsView(tag: spending.tag, period: spentPeriod)
                    } label: {
                        LabeledContent(
                            "\(spending.tag) \(spending.count)건",
                            value: spending.totals.formattedList(locale: locale)
                        )
                    }
                }
            } header: {
                Text("태그")
                    .foregroundStyle(Color.supporting)
            }
        }
        let largest = largestExpenses
        if !largest.isEmpty {
            Section {
                ForEach(largest) { expense in
                    Button {
                        edit(expense)
                    } label: {
                        ExpenseRow(expense: expense)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("가장 큰 지출")
                    .foregroundStyle(Color.supporting)
            }
        }
        Section {
            ForEach(summary.months) { month in
                Button {
                    self.month = month.start
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        AdaptiveRow {
                            Text(name(of: month))
                        } trailing: {
                            AmountsText(amounts: month.totals)
                        }
                        if let share = summary.share(of: month) {
                            ProgressView(value: share)
                                .accessibilityHidden(true)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("year-month")
            }
        } header: {
            Text("월별")
                .foregroundStyle(Color.supporting)
        }
    }

    private var spentPeriod: Range<Date>? {
        TitleSpending.period(yearOf: year, today: today, calendar: calendar)
    }

    private var repeatedTitles: [TitleSpending] {
        (try? TitleSpending.most(in: spentValues)) ?? []
    }

    private var tagTotals: [TagSpending] {
        (try? TagSpending.all(in: spentValues)) ?? []
    }

    private var spentValues: [ValidExpense] {
        guard let spentPeriod else { return [] }
        return expenses
            .compactMap { try? $0.values(in: calendar) }
            .filter { spentPeriod.contains($0.spentAt) }
    }

    private var priceRises: [PriceRise] {
        guard let spentPeriod else { return [] }
        return subscriptions
            .filter(\.hasPayments)
            .compactMap { try? $0.planned(in: calendar) }
            .compactMap { PriceRise($0, in: spentPeriod, calendar: calendar) }
            .sorted { $0.name < $1.name }
    }

    private var largestExpenses: [Expense] {
        guard let spentPeriod else { return [] }
        let spent = expenses.filter { spentPeriod.contains($0.spentDate(in: calendar)) }
        return ExpenseGroup.largest(of: spent, calendar: calendar)
    }

    private func edit(_ expense: Expense) {
        guard let draft = try? ExpenseDraft(expense: expense, calendar: calendar, locale: locale) else {
            return
        }
        editor = ExpenseEditor(draft: draft, expense: expense)
    }

    private func message(for summary: YearSummary) -> String? {
        SummaryMessage(
            summary: summary, year: year, today: today, calendar: calendar, locale: locale
        ).text
    }

    private func file(of summary: YearSummary) -> CSVFile {
        let exporter = CSVExporter(calendar: calendar)
        let start = summary.months.first?.start ?? year
        return CSVFile(name: "year-\(calendar.component(.year, from: start)).csv") {
            exporter.year(summary) { $0.displayName }
        }
    }

    private func row(_ title: String, _ totals: [Money]) -> some View {
        LabeledContent(title, value: totals.formattedList(locale: locale))
    }

    private func name(of month: YearSummary.Month) -> String {
        month.start.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month()
        )
    }
}
