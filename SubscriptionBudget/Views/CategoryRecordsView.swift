import SwiftData
import SwiftUI

struct CategoryRecordsView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @Query private var subscriptions: [RecurringSubscription]
    @Query private var budgets: [CategoryBudget]
    @State private var editor: ExpenseEditor?
    @State private var subscriptionEditor: SubscriptionEditor?
    @State private var errorMessage: String?

    let category: SpendingCategory
    let month: Date
    let today: Date

    var body: some View {
        List {
            switch records {
            case .success(let records):
                content(for: records)
            case .failure:
                Text("내역을 불러올 수 없어요")
                    .foregroundStyle(Color.warning)
            }
        }
        .navigationTitle(category.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("지출 추가", systemImage: "plus") {
                editor = ExpenseEditor(
                    draft: ExpenseDraft(category: category, monthOf: month, today: .now, calendar: calendar)
                )
            }
        }
        .expenseSheet($editor)
        .subscriptionSheet($subscriptionEditor)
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

    private var records: Result<MonthRecords, Error> {
        Result {
            try MonthRecords(
                expenses: expenses,
                subscriptions: subscriptions,
                monthOf: month,
                calendar: calendar
            )
        }
    }

    private var trend: SpendingTrend? {
        try? SpendingTrend(
            expenses: expenses,
            subscriptions: subscriptions,
            category: category,
            endingAt: month,
            calendar: calendar
        )
    }

    private var comparison: MonthComparison? {
        try? MonthComparison(
            expenses: expenses,
            subscriptions: subscriptions,
            category: category,
            monthOf: month,
            today: today,
            calendar: calendar
        )
    }

    @ViewBuilder
    private func content(for records: MonthRecords) -> some View {
        let expenses = records.expenses(in: category, calendar: calendar)
        let payments = records.payments(in: category)
        Section {
            if let summary = summary(of: records) {
                CategorySummaryRow(summary: summary)
                if let comparison {
                    MonthComparisonRow(comparison: comparison)
                }
                if let allowance = allowance(for: summary) {
                    Text("오늘부터 \(allowance.days)일 동안 하루 \(allowance.money.formatted(locale: locale))까지 쓸 수 있어요")
                }
                if let excess = excess(over: summary.budget, in: records) {
                    WarningRow(
                        text: "이대로 쓰면 월말에 예산을 약 \(excess.formatted(locale: locale)) 넘어요",
                        isUrgent: false
                    )
                }
            }
            if expenses.isEmpty, payments.isEmpty {
                Text("이 달에는 기록이 없어요")
                    .foregroundStyle(Color.supporting)
            }
        } header: {
            Text(month, format: .dateTime.year().month())
                .foregroundStyle(Color.supporting)
        }
        if let trend, trend.hasSeveralMonths {
            Section {
                SpendingTrendView(trend: trend)
            } header: {
                Text("최근 6개월")
                    .foregroundStyle(Color.supporting)
            }
        }
        if !expenses.isEmpty {
            Section {
                ForEach(expenses) { expense in
                    Button {
                        edit(expense)
                    } label: {
                        ExpenseRow(expense: expense)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("지출 \(expenses.count)건")
                    .foregroundStyle(Color.supporting)
            }
        }
        if !payments.isEmpty {
            Section {
                ForEach(payments, content: paymentRow)
            } header: {
                Text("구독 결제 \(payments.count)건")
                    .foregroundStyle(Color.supporting)
            }
        }
    }

    private func paymentRow(_ payment: PlannedPayment) -> some View {
        AdaptiveRow {
            VStack(alignment: .leading) {
                Text(payment.name)
                Text(day(of: payment))
                    .font(.caption)
                    .foregroundStyle(Color.supporting)
            }
        } trailing: {
            Text(payment.money.formatted(locale: locale))
        }
        .opensSubscription {
            subscriptionEditor = SubscriptionEditor(
                paying: payment,
                among: subscriptions,
                calendar: calendar,
                locale: locale
            )
        }
    }

    private func day(of payment: PlannedPayment) -> String {
        let day = payment.date.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
                .month().day()
        )
        let isAhead = calendar.compare(payment.date, to: today, toGranularity: .day) == .orderedDescending
        return isAhead ? "\(day) 결제 예정" : day
    }

    private func summary(of records: MonthRecords) -> CategorySummary? {
        let summary = try? MonthlySummary(
            records: records, budgets: budgets, monthOf: month, calendar: calendar
        )
        return summary?.categories.first { $0.category == category }
    }

    private func allowance(for summary: CategorySummary) -> DailyAllowance? {
        summary.budget.flatMap {
            DailyAllowance(budget: $0, monthOf: month, today: today, calendar: calendar)
        }
    }

    private func excess(over budget: BudgetStatus?, in records: MonthRecords) -> Money? {
        budget.flatMap { budget in
            let forecast = try? MonthForecast(
                records: records, category: category, monthOf: month, today: today, calendar: calendar
            )
            return forecast?.excess(over: budget)
        }
    }

    private func edit(_ expense: Expense) {
        do {
            editor = ExpenseEditor(
                draft: try ExpenseDraft(expense: expense, calendar: calendar, locale: locale),
                expense: expense
            )
        } catch {
            errorMessage = "이 지출을 열 수 없어요"
        }
    }
}
