import SwiftUI

struct HistoryRewriteSection: View {
    @Binding var rewritesHistory: Bool
    let keepingExplanation: String
    let rewritingExplanation: String

    var body: some View {
        Section {
            Toggle("지난 기록도 바꾸기", isOn: $rewritesHistory)
            Text(rewritesHistory ? rewritingExplanation : keepingExplanation)
                .font(.footnote)
                .foregroundStyle(Color.supporting)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
