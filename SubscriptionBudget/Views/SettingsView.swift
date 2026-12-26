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
