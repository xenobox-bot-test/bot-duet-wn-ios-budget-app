import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.calendar) private var calendar
    @Query private var expenses: [Expense]
    @Query private var subscriptions: [RecurringSubscription]
    @Query private var budgets: [CategoryBudget]
    @State private var today = Date.now
    @State private var editor: ExpenseEditor?

    var body: some View {
        TabView {
            DashboardView(today: today)
                .tabItem { Label("요약", systemImage: "chart.pie") }
                .badge(exceededCount)
            HomeView(today: today)
                .tabItem { Label("구독", systemImage: "repeat") }
            ExpenseListView()
                .tabItem { Label("지출", systemImage: "creditcard") }
            MonthlyPlanView(today: today)
                .tabItem { Label("월별", systemImage: "calendar") }
        }
        .onReceive(
            NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)
        ) { _ in today = .now }
        .expenseSheet($editor)
        .onChange(of: QuickActions.shared.requested, initial: true) {
            if QuickActions.shared.takeRequest() == .addExpense {
                editor = ExpenseEditor(draft: ExpenseDraft(today: .now))
            }
        }
    }

    private var exceededCount: Int {
        guard !budgets.isEmpty else { return 0 }
        let summary = try? MonthlySummary(
            expenses: expenses,
            subscriptions: subscriptions,
            budgets: budgets,
            monthOf: today,
            calendar: calendar
        )
        return summary?.budgets(at: .exceeded).count ?? 0
    }
}
