import SwiftUI

struct SplitAmountRows: View {
    private struct Split: Equatable {
        let original: String
        let share: String
    }

    @Environment(\.locale) private var locale
    @Binding var text: String
    @State private var people = AmountShare.people.lowerBound
    @State private var split: Split?

    let currency: Currency

    var body: some View {
        if let split, split.share == text {
            Button("나누기 전 금액으로 되돌리기") {
                text = split.original
                self.split = nil
            }
        } else if let share = AmountShare.share(of: text, among: people, currency: currency, locale: locale) {
            Stepper("\(people)명이 나눠 내기", value: $people, in: AmountShare.people)
            Button("내 몫 \(share.formatted(locale: locale))으로 바꾸기") {
                let shareText = AmountParser.editableText(for: share, locale: locale)
                split = Split(original: text, share: shareText)
                text = shareText
            }
        }
    }
}
