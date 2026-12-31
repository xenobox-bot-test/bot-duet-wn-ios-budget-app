import SwiftUI

struct LockScreenMonthView: View {
    let state: WidgetState
    let isInline: Bool

    var body: some View {
        if isInline {
            Text(state.lockScreenLines.first ?? "")
                .privacySensitive(state.showsAmounts)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(state.lockScreenLines.enumerated()), id: \.offset) { index, line in
                    Text(line)
                        .font(index == 0 ? .headline : .caption)
                        .minimumScaleFactor(0.7)
                        .lineLimit(state.showsAmounts ? 1 : 3)
                        .privacySensitive(state.showsAmounts)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}
