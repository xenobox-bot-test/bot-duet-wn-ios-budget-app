import SwiftData
import SwiftUI

@main
struct SubscriptionBudgetApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    private let store = AppStore.shared
    private let reminderCenter: any ReminderCenter
    @State private var lock = AppLock.make()
    @State private var recordReminder: RecordReminder
    @State private var summaryReminder: SummaryReminder

    init() {
        #if DEBUG
        UITestSeed.stopAnimations()
        #endif
        let center = AppReminderCenter.make()
        reminderCenter = center
        _recordReminder = State(initialValue: RecordReminder.make(center: center))
        _summaryReminder = State(initialValue: SummaryReminder(defaults: .app, center: center))
    }

    var body: some Scene {
        WindowGroup {
            switch store {
            case .success(let container):
                RootView()
                    .modifier(PaymentReminderSync())
                    .modifier(WidgetSync())
                    .modifier(AppLockGate(lock: lock))
                    .modifier(ChosenAppearance())
                    .environment(\.reminderCenter, reminderCenter)
                    .environment(recordReminder)
                    .environment(summaryReminder)
                    .defaultAppStorage(.app)
                    .modelContainer(container)
            case .failure:
                ContentUnavailableView(
                    "가계부를 열지 못했어요",
                    systemImage: "externaldrive.badge.exclamationmark",
                    description: Text("저장된 기록은 지우지 않았어요. 앱을 최신 버전으로 업데이트한 뒤 다시 열어 주세요.")
                )
            }
        }
    }
}
