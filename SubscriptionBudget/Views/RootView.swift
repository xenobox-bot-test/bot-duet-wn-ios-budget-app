import SwiftData
import SwiftUI

struct RootView: View {
    private enum Screen {
        case summary
        case subscriptions
        case expenses
        case plan
    }

    @Environment(\.calendar) private var calendar
    @Query private var expenses: [Expense]
    @Query private var subscriptions: [RecurringSubscription]
    @Query private var budgets: [CategoryBudget]
    @State private var today = Date.now
    @State private var editor: ExpenseEditor?
    @State private var screen = Screen.summary
    @State private var summaryMonth = Date.now
    @State private var openedSummaries = 0

    var body: some View {
        TabView(selection: $screen) {
            DashboardView(month: $summaryMonth, today: today)
                .id(openedSummaries)
                .tabItem { Label("요약", systemImage: "chart.pie") }
                .badge(exceededCount)
                .tag(Screen.summary)
            HomeView(today: today)
                .tabItem { Label("구독", systemImage: "repeat") }
                .tag(Screen.subscriptions)
            ExpenseListView()
                .tabItem { Label("지출", systemImage: "creditcard") }
                .tag(Screen.expenses)
            MonthlyPlanView(today: today)
                .tabItem { Label("월별", systemImage: "calendar") }
                .tag(Screen.plan)
        }
        .onReceive(
            NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)
        ) { _ in today = .now }
        .expenseSheet($editor)
        .onOpenURL { link in
            QuickActions.shared.request(opened: link, whilePresenting: QuickActions.isPresenting)
        }
        .onChange(of: QuickActions.shared.requested, initial: true) {
            switch QuickActions.shared.takeRequest() {
            case .addExpense: editor = ExpenseEditor(draft: ExpenseDraft(today: .now))
            case .lastMonthSummary: openLastMonth()
            case nil: break
            }
        }
    }

    private func openLastMonth() {
        summaryMonth = calendar.date(byAdding: .month, value: -1, to: .now) ?? .now
        openedSummaries += 1
        screen = .summary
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
