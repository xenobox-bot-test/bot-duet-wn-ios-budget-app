import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("구독", systemImage: "repeat") }
            MonthlyPlanView()
                .tabItem { Label("월별", systemImage: "calendar") }
        }
    }
}
