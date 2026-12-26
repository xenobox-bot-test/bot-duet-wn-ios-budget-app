import SwiftUI

struct WarningRow: View {
    let text: String
    var isUrgent = true
    var systemImage: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Image(systemName: systemImage ?? (isUrgent ? "exclamationmark.triangle.fill" : "gauge.with.needle"))
                .accessibilityHidden(true)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(isUrgent ? Color.warning : Color.primary)
    }
}
