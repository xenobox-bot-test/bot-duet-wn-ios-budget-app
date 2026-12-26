import SwiftUI

struct AmountStepsRow: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var text: String

    let currency: Currency

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            Menu("금액 더하기") {
                ForEach(AmountStep.steps(in: currency), id: \.minorUnits, content: button)
            }
        } else {
            HStack(spacing: 4) {
                ForEach(AmountStep.steps(in: currency), id: \.minorUnits, content: button)
            }
            .font(.subheadline)
            .buttonStyle(.borderless)
        }
    }

    private func button(_ step: Money) -> some View {
        let sum = AmountStep.adding(step, to: text, locale: locale)
        let amount = step.formatted(locale: locale)
        return Button {
            if let sum { text = sum }
        } label: {
            Text("+\(amount)")
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("\(amount) 더하기")
        .disabled(sum == nil)
    }
}
