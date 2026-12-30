import SwiftUI

struct SummaryReminderSection: View {
    @Environment(SummaryReminder.self) private var reminder
    @State private var isDenied = false

    var body: some View {
        Section {
            Toggle("지난달 요약 알림", isOn: Binding(get: { reminder.isOn }, set: turn))
            if isDenied {
                Text("이 앱의 알림이 꺼져 있어요. 설정 앱에서 알림을 허용한 뒤 다시 켜 주세요.")
                    .font(.footnote)
                    .foregroundStyle(Color.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } footer: {
            Text("매달 1일 오전 9시에 지난달 요약을 보라고 알려 줘요.")
                .foregroundStyle(Color.supporting)
                .fixedSize(horizontal: false, vertical: true)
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
