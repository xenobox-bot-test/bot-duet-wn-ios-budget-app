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
                Text("앱을 열 때 얼굴, 지문 또는 기기 암호로 확인하고, 결제 알림에서는 금액을 숨겨요.")
                    .foregroundStyle(Color.supporting)
                    .fixedSize(horizontal: false, vertical: true)
            }
            RecordReminderSection()
            Section {
                Text("단축어 앱이나 Siri에서 ‘지출 기록’을 쓰면 앱을 열지 않고 지출을 남길 수 있어요.")
                Text("홈 화면에서 앱 아이콘을 길게 눌러 ‘지출 추가’를 고르면 입력 화면이 바로 열려요.")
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
