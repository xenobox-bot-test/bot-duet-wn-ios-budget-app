import SwiftUI

struct PaymentReminderTimeSection: View {
    @Environment(\.calendar) private var calendar
    @AppStorage(ReminderPlanner.minutesKey) private var minutes = ReminderPlanner.usualMinutes

    var body: some View {
        Section {
            DatePicker("결제를 알릴 시각", selection: time, displayedComponents: .hourAndMinute)
        } footer: {
            Text("결제 알림을 켠 구독은 모두 이 시각에 알려 줘요. 며칠 전에 알릴지는 구독마다 골라요.")
                .foregroundStyle(Color.supporting)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var time: Binding<Date> {
        Binding {
            let start = ReminderPlanner.valid(minutes)
            return calendar.date(bySettingHour: start / 60, minute: start % 60, second: 0, of: .now) ?? .now
        } set: {
            let parts = calendar.dateComponents([.hour, .minute], from: $0)
            minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
    }
}
