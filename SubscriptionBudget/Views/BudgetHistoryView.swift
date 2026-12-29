import SwiftData
import SwiftUI

struct BudgetHistoryView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @Query private var subscriptions: [RecurringSubscription]
    @Query private var budgets: [CategoryBudget]

    let today: Date

    var body: some View {
        List {
            if let histories {
                if histories.isEmpty {
                    Text("지난달까지 정해 둔 예산이 없어요")
                        .foregroundStyle(Color.supporting)
                }
                ForEach(histories, content: section)
            } else {
                Text("지난 예산을 계산할 수 없어요")
                    .foregroundStyle(Color.warning)
            }
        }
        .navigationTitle("지난 예산")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var histories: [BudgetHistory]? {
        try? BudgetHistory.all(
            expenses: expenses,
            subscriptions: subscriptions,
            budgets: budgets,
            before: today,
            calendar: calendar
        )
    }

    private func section(for history: BudgetHistory) -> some View {
        Section {
            Text("\(history.months.count)달 가운데 \(history.keptCount)달을 지켰어요")
                .font(.headline)
            ForEach(history.months) { month in
                VStack(alignment: .leading, spacing: 6) {
                    Text(name(of: month.start))
                    BudgetProgress(budget: month.status)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text(history.scope.displayName)
                .foregroundStyle(Color.supporting)
        }
    }

    private func name(of month: Date) -> String {
        month.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).year().month()
        )
    }
}
