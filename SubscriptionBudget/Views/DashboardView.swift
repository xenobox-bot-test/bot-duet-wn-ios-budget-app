import SwiftData
import SwiftUI

struct DashboardView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @Query private var subscriptions: [RecurringSubscription]
    @Query private var budgets: [CategoryBudget]
    @AppStorage(HiddenSummaryRows.key) private var hiddenRows = HiddenSummaryRows()
    @State private var month = Date.now
    @State private var editor: ExpenseEditor?
    @State private var subscriptionEditor: SubscriptionEditor?

    let today: Date

    var body: some View {
        NavigationStack {
            List {
                Section {
                    PeriodPicker(date: $month)
                }
                switch monthly {
                case .success(let monthly):
                    content(
                        for: monthly.summary,
                        forecast: forecast(for: monthly.records),
                        noSpendDays: noSpendDays(in: monthly.records)
                    )
                    if hiddenRows.shows(.largestExpenses) {
                        largest(in: monthly.records)
                    }
                case .failure:
                    Text("요약을 계산할 수 없어요")
                        .foregroundStyle(Color.warning)
                }
            }
            .navigationTitle("월간 요약")
            .navigationDestination(for: SpendingCategory.self) {
                CategoryRecordsView(category: $0, month: month, today: today)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Label("설정", systemImage: "gearshape")
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    NavigationLink("예산") { BudgetSettingsView() }
                    Button("지출 추가", systemImage: "plus") {
                        editor = ExpenseEditor(draft: ExpenseDraft(today: .now))
                    }
                }
            }
            .expenseSheet($editor)
            .subscriptionSheet($subscriptionEditor)
        }
    }

    private func openSubscription(paying payment: PlannedPayment) {
        subscriptionEditor = SubscriptionEditor(
            paying: payment,
            among: subscriptions,
            calendar: calendar,
            locale: locale
        )
    }

    private var yearName: String {
        month.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).year()
        )
    }

    private var monthly: Result<(records: MonthRecords, summary: MonthlySummary), Error> {
        Result {
            let records = try MonthRecords(
                expenses: expenses,
                subscriptions: subscriptions,
                monthOf: month,
                calendar: calendar
            )
            let summary = try MonthlySummary(
                records: records, budgets: budgets, monthOf: month, calendar: calendar
            )
            return (records, summary)
        }
    }

    private var upcoming: UpcomingPayments? {
        guard
            calendar.isDate(month, equalTo: today, toGranularity: .month),
            subscriptions.contains(where: \.isActive),
            let planned = try? subscriptions.filter(\.hasPayments).map({ try $0.planned(in: calendar) })
        else { return nil }
        return UpcomingPayments(subscriptions: planned, from: today, calendar: calendar)
    }

    private var trend: SpendingTrend? {
        try? SpendingTrend(
            expenses: expenses,
            subscriptions: subscriptions,
            endingAt: month,
            calendar: calendar
        )
    }

    private var spentToday: DaySpending? {
        guard calendar.isDate(month, equalTo: today, toGranularity: .month) else { return nil }
        return try? DaySpending(expenses: expenses, on: today, calendar: calendar)
    }

    private var spentThisWeek: WeekSpending? {
        guard
            calendar.isDate(month, equalTo: today, toGranularity: .month),
            let week = try? WeekSpending(expenses: expenses, weekOf: today, today: today, calendar: calendar),
            !week.expenses.isEmpty
        else { return nil }
        return week
    }

    private func noSpendDays(in records: MonthRecords) -> NoSpendDays? {
        guard let first = expenses.min(by: { $0.spentAt < $1.spentAt }) else { return nil }
        return NoSpendDays(
            spentOn: records.expenses.map { $0.spentDate(in: calendar) },
            since: first.spentDate(in: calendar),
            monthOf: month,
            today: today,
            calendar: calendar
        )
    }

    private func forecast(for records: MonthRecords) -> MonthForecast? {
        try? MonthForecast(records: records, monthOf: month, today: today, calendar: calendar)
    }

    private var comparison: MonthComparison? {
        try? MonthComparison(
            expenses: expenses,
            subscriptions: subscriptions,
            monthOf: month,
            today: today,
            calendar: calendar
        )
    }

    @ViewBuilder
    private func content(
        for summary: MonthlySummary,
        forecast: MonthForecast?,
        noSpendDays: NoSpendDays?
    ) -> some View {
        let exceeded = summary.budgets(at: .exceeded)
        let near = summary.budgets(at: .near)
        if !exceeded.isEmpty || !near.isEmpty {
            Section {
                if !exceeded.isEmpty {
                    WarningRow(text: "예산을 넘었어요: \(differences(exceeded))")
                }
                if !near.isEmpty {
                    WarningRow(text: "한도에 가까워요: \(differences(near)) 남음", isUrgent: false)
                }
            }
        }
        if hiddenRows.shows(.upcomingPayments), let upcoming {
            UpcomingPaymentsSection(upcoming: upcoming, open: openSubscription)
        }
        Section("합계") {
            LabeledContent("전체", value: text(summary.totals))
                .font(.headline)
            WonTotalLink(totals: summary.totals)
            IncomeBalanceRow(totals: summary.totals, month: month)
            if let budget = summary.totalBudget {
                totalBudget(budget, excess: forecast?.excess(over: budget))
            }
            if hiddenRows.shows(.monthComparison), let comparison {
                NavigationLink {
                    MonthPaceView(month: month, today: today)
                } label: {
                    MonthComparisonRow(comparison: comparison)
                }
            }
            LabeledContent("지출", value: text(summary.expenseTotals))
            if hiddenRows.shows(.spentToday), let spentToday {
                NavigationLink {
                    DayRecordsView(day: today)
                } label: {
                    LabeledContent("오늘 쓴 돈 \(spentToday.count)건", value: text(spentToday.totals))
                }
            }
            if hiddenRows.shows(.spentThisWeek), let spentThisWeek {
                NavigationLink {
                    WeekRecordsView(today: today)
                } label: {
                    LabeledContent(
                        "이번 주 쓴 돈 \(spentThisWeek.expenses.count)건", value: text(spentThisWeek.totals)
                    )
                }
            }
            if hiddenRows.shows(.noSpendDays), let noSpendDays {
                LabeledContent("무지출", value: text(noSpendDays))
            }
            LabeledContent("구독 결제", value: text(summary.subscriptionTotals))
            if hiddenRows.shows(.forecast), let forecast {
                LabeledContent("이대로 쓰면 월말에", value: "약 \(text(forecast.totals))")
            }
            if let message = message(for: summary) {
                ShareLink(item: message) {
                    Label("이 달 요약 보내기", systemImage: "square.and.arrow.up")
                }
            }
        }
        if let trend, !trend.currencies.isEmpty {
            Section("최근 6개월") {
                SpendingTrendView(trend: trend)
                NavigationLink("\(yearName) 요약") {
                    YearSummaryView(month: $month, today: today)
                }
            }
        }
        Section("카테고리") {
            if summary.categories.isEmpty {
                Text("이 달에는 기록이 없어요")
                    .foregroundStyle(Color.supporting)
            }
            ForEach(summary.categories.largestFirst()) { summary in
                NavigationLink(value: summary.category) {
                    CategorySummaryRow(summary: summary)
                }
            }
        }
    }

    @ViewBuilder
    private func largest(in records: MonthRecords) -> some View {
        let expenses = records.largestExpenses(calendar: calendar)
        if !expenses.isEmpty {
            Section("가장 큰 지출") {
                ForEach(expenses) { expense in
                    Button {
                        edit(expense)
                    } label: {
                        ExpenseRow(expense: expense)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func edit(_ expense: Expense) {
        guard let draft = try? ExpenseDraft(expense: expense, calendar: calendar, locale: locale) else {
            return
        }
        editor = ExpenseEditor(draft: draft, expense: expense)
    }

    private func message(for summary: MonthlySummary) -> String? {
        SummaryMessage(summary: summary, month: month, calendar: calendar, locale: locale).text
    }

    private func totalBudget(_ budget: BudgetStatus, excess: Money?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            BudgetProgress(budget: budget)
            if let allowance = DailyAllowance(
                budget: budget, monthOf: month, today: today, calendar: calendar
            ) {
                Text("오늘부터 \(allowance.days)일 동안 하루 \(allowance.money.formatted(locale: locale))까지 쓸 수 있어요")
                    .font(.caption)
                    .foregroundStyle(Color.supporting)
            }
            if let excess {
                Text("이대로 쓰면 월말에 예산을 약 \(excess.formatted(locale: locale)) 넘어요")
                    .font(.caption)
                    .foregroundStyle(Color.warning)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func differences(_ budgets: [(scope: BudgetScope, status: BudgetStatus)]) -> String {
        budgets
            .map { "\($0.scope.displayName) \($0.status.difference.formatted(locale: locale))" }
            .joined(separator: ", ")
    }

    private func text(_ days: NoSpendDays) -> String {
        days.streak > 1 ? "\(days.count)일, \(days.streak)일째 이어 가는 중" : "\(days.count)일"
    }

    private func text(_ amounts: [Money]) -> String {
        amounts.formattedList(locale: locale)
    }
}
