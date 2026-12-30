import SwiftData
import SwiftUI

struct WidgetSync: ViewModifier {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppLock.self) private var lock
    @Query private var expenses: [Expense]
    @Query private var subscriptions: [RecurringSubscription]
    @Query private var budgets: [CategoryBudget]
    @State private var today = Date.now

    func body(content: Content) -> some View {
        content
            .onChange(of: snapshot, initial: true) { _, snapshot in
                snapshot?.publish()
            }
            .onChange(of: scenePhase) {
                if scenePhase == .active { today = .now }
            }
    }

    private var snapshot: WidgetSnapshot? {
        try? WidgetSnapshot(
            expenses: expenses,
            subscriptions: subscriptions,
            budgets: budgets,
            isHidden: lock.isEnabled,
            at: today,
            calendar: calendar,
            locale: locale
        )
    }
}
