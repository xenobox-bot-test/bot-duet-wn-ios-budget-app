import SwiftUI

struct SettingsView: View {
    @Environment(AppLock.self) private var lock
    @State private var message: String?

    var body: some View {
        Form {
            Section {
                Toggle("앱 잠금", isOn: Binding(get: { lock.isEnabled }, set: change))
                if let message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(Color.warning)
                }
            } footer: {
                Text("앱을 열거나 다시 돌아올 때 Face ID, Touch ID 또는 기기 암호로 확인해요.")
                    .foregroundStyle(Color.supporting)
            }
            Section {
                NavigationLink("요약에 보일 항목") { SummaryRowsView() }
                AppearancePicker()
                SpendingCurrencyPicker()
            }
            RecordReminderSection()
            SummaryReminderSection()
            PaymentReminderTimeSection()
            BackupSection()
            Section {
                Text("단축어 앱이나 Siri에서 ‘지출 기록’을 쓰면 앱을 열지 않고 지출을 남길 수 있어요.")
                Text("‘쓴 돈 확인’을 쓰면 오늘과 이번 달에 쓴 돈을 알려 줘요.")
                Text("‘낼 구독료 확인’을 쓰면 7일 안의 결제를 알려 줘요.")
                Text("홈 화면에서 앱 아이콘을 길게 눌러 ‘지출 추가’를 고르면 입력 화면이 바로 열려요.")
                Text("위젯을 놓으면 이번 달 합계를 보고 바로 지출을 적을 수 있어요.")
                Text("잠금 화면에 위젯을 놓으면 남은 예산을 앱을 열지 않고 볼 수 있어요.")
            } header: {
                Text("빠른 기록")
                    .foregroundStyle(Color.supporting)
            }
        }
        .navigationTitle("설정")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func change(to isEnabled: Bool) {
        Task {
            message = switch await lock.setEnabled(isEnabled) {
            case .passed: nil
            case .failed: "본인인지 확인하지 못해서 바꾸지 않았어요."
            case .noPasscode: "기기 암호가 꺼져 있어요. 설정 앱에서 암호를 켠 뒤 다시 시도해 주세요."
            }
        }
    }
}
