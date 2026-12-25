import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem { Label("요약", systemImage: "chart.pie") }
            HomeView()
                .tabItem { Label("구독", systemImage: "repeat") }
            ExpenseListView()
                .tabItem { Label("지출", systemImage: "creditcard") }
            MonthlyPlanView()
                .tabItem { Label("월별", systemImage: "calendar") }
        }
    }
}
