import SwiftUI

struct WarningRow: View {
    let text: String
    var isUrgent = true

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Image(systemName: isUrgent ? "exclamationmark.triangle.fill" : "gauge.with.needle")
                .accessibilityHidden(true)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(isUrgent ? Color.warning : Color.primary)
    }
}
