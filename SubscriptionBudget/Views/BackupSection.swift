import SwiftData
import SwiftUI

struct BackupSection: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.calendar) private var calendar
    @State private var isChoosingFile = false
    @State private var isAsking = false
    @State private var missing: Backup?
    @State private var result: String?
    @State private var errorMessage: String?

    var body: some View {
        Section {
            ShareLink(
                item: BackupFile(container: modelContext.container, timeZone: calendar.timeZone),
                preview: SharePreview("가계부 백업")
            ) {
                Label("모든 기록 백업하기", systemImage: "square.and.arrow.up")
            }
            Button {
                result = nil
                errorMessage = nil
                isChoosingFile = true
            } label: {
                Label("백업에서 되살리기", systemImage: "arrow.counterclockwise")
            }
            .recordImporter(.backup, isPresented: $isChoosingFile, errorMessage: $errorMessage, open: open)
            .alert("백업에서 되살릴까요?", isPresented: $isAsking, presenting: missing) { missing in
                Button("취소", role: .cancel) {}
                Button("되살리기") { restore(missing) }
            } message: { missing in
                Text("더할 기록: \(missing.contents)\n지금 있는 기록은 그대로 둬요. 백업한 뒤에 지운 기록은 다시 생겨요.")
            }
            if let result {
                Text(result)
                    .font(.footnote)
                    .foregroundStyle(Color.supporting)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(Color.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } header: {
            Text("백업")
                .foregroundStyle(Color.supporting)
        } footer: {
            Text("지출, 구독, 예산과 영수증 사진을 파일 하나에 담아요. 휴대폰을 바꾸면 이 파일로 되살릴 수 있어요.")
                .foregroundStyle(Color.supporting)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var store: BackupStore {
        BackupStore(context: modelContext, defaults: .app)
    }

    private func open(_ url: URL) async throws {
        let found = try await store.missing(from: Backup.read(url))
        if found.isEmpty {
            result = "백업에 있는 기록이 모두 앱에 있어요."
        } else {
            missing = found
            isAsking = true
        }
    }

    private func restore(_ backup: Backup) {
        do {
            result = "되살린 기록: \(try store.restore(backup).contents)"
        } catch {
            errorMessage = "되살리지 못했어요. 아무것도 더하지 않았어요."
        }
    }
}
