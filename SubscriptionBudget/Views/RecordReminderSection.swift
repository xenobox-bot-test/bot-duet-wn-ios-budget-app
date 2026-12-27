import SwiftUI

struct RecordReminderSection: View {
    @Environment(\.calendar) private var calendar
    @Environment(RecordReminder.self) private var reminder
    @State private var isDenied = false

    var body: some View {
        Section {
            Toggle("매일 지출 적기 알림", isOn: Binding(get: { reminder.daily != nil }, set: turn))
            if reminder.daily != nil {
                DatePicker("알림 시각", selection: time, displayedComponents: .hourAndMinute)
            }
            if isDenied {
                Text("이 앱의 알림이 꺼져 있어요. 설정 앱에서 알림을 허용한 뒤 다시 켜 주세요.")
                    .font(.footnote)
                    .foregroundStyle(Color.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } footer: {
            Text("정한 시각에 오늘 쓴 돈을 적었는지 물어봐요.")
                .foregroundStyle(Color.supporting)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var time: Binding<Date> {
        Binding {
            let daily = reminder.daily ?? DailyReminder(minutes: RecordReminder.usualMinutes)
            return calendar.date(bySettingHour: daily.hour, minute: daily.minute, second: 0, of: .now) ?? .now
        } set: {
            let parts = calendar.dateComponents([.hour, .minute], from: $0)
            reminder.change(to: (parts.hour ?? 0) * 60 + (parts.minute ?? 0))
        }
    }

    private func turn(_ isOn: Bool) {
        Task {
            if isOn {
                isDenied = await !reminder.turnOn()
            } else {
                isDenied = false
                await reminder.turnOff()
            }
        }
    }
}
