import SwiftUI

struct UndoBar: View {
    let message: String
    let undo: () -> Void
    let close: () -> Void

    var body: some View {
        AdaptiveRow {
            Text(message)
                .lineLimit(2)
        } trailing: {
            HStack {
                Button(action: undo) {
                    Text("되돌리기")
                        .bold()
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                Button(action: close) {
                    Label("닫기", systemImage: "xmark")
                        .labelStyle(.iconOnly)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 4)
        .background(Color(uiColor: .secondarySystemBackground))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("undo-bar")
        .onAppear { AccessibilityNotification.Announcement(message).post() }
    }
}
