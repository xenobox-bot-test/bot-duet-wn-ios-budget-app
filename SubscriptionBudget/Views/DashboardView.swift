import SwiftData
import SwiftUI

struct DashboardView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @Query private var subscriptions: [RecurringSubscription]
    @Query private var budgets: [CategoryBudget]
    @State private var month = Date.now

    var body: some View {
        NavigationStack {
            List {
                Section {
                    MonthPicker(month: $month)
                }
                switch summary {
                case .success(let summary):
                    content(for: summary)
                case .failure:
                    Text("요약을 계산할 수 없어요")
                        .foregroundStyle(Color.warning)
                }
            }
            .navigationTitle("월간 요약")
            .toolbar {
                NavigationLink("예산") { BudgetSettingsView() }
            }
        }
    }

    private var summary: Result<MonthlySummary, Error> {
        Result {
            let plan = MonthlyPlan(
                subscriptions: try subscriptions.filter(\.hasPayments).map { try $0.planned(in: calendar) },
                monthOf: month,
                calendar: calendar
            )
            let monthlyExpenses = expenses.filter {
                calendar.isDate($0.spentDate(in: calendar), equalTo: month, toGranularity: .month)
            }
            return try MonthlySummary(
                expenses: monthlyExpenses.map {
                    SpendingItem(category: $0.category, money: try $0.money())
                },
                subscriptions: plan.payments.map {
                    SpendingItem(category: $0.category, money: $0.money)
                },
                limits: budgets.compactMap { try $0.limit(inMonthOf: month, calendar: calendar) }
            )
        }
    }

    @ViewBuilder
    private func content(for summary: MonthlySummary) -> some View {
        if !summary.exceededCategories.isEmpty {
            Section {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .accessibilityHidden(true)
                    Text(exceededMessage(summary))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(Color.warning)
            }
        }
        Section("합계") {
            LabeledContent("전체", value: text(summary.totals))
                .font(.headline)
            LabeledContent("지출", value: text(summary.expenseTotals))
            LabeledContent("구독 결제", value: text(summary.subscriptionTotals))
        }
        Section("카테고리") {
            if summary.categories.isEmpty {
                Text("이 달에는 기록이 없어요")
                    .foregroundStyle(Color.supporting)
            }
            ForEach(summary.categories) { CategorySummaryRow(summary: $0) }
        }
    }

    private func exceededMessage(_ summary: MonthlySummary) -> String {
        let names = summary.exceededCategories.map(\.displayName).joined(separator: ", ")
        return "예산을 넘었어요: \(names)"
    }

    private func text(_ amounts: [Money]) -> String {
        amounts.formattedList(locale: locale)
    }
}
