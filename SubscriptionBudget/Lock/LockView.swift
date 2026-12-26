import SwiftUI

struct LockView: View {
    let lock: AppLock

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "lock.fill")
                .font(.largeTitle)
                .foregroundStyle(Color.supporting)
                .accessibilityHidden(true)
            if lock.isLocked {
                Text("가계부가 잠겨 있어요")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                Button {
                    Task { await lock.unlock() }
                } label: {
                    Text("잠금 해제")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
    }
}
