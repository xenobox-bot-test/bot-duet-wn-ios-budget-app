import SwiftUI

struct AmountStepsRow: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var text: String

    let currency: Currency

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            ForEach(AmountStep.mainSteps(in: currency), id: \.minorUnits) { step in
                button(step) { Text("+\(step.formatted(locale: locale))") }
            }
        } else {
            HStack(spacing: 4) {
                ForEach(AmountStep.steps(in: currency), id: \.minorUnits) { step in
                    button(step) {
                        Text("+\(step.formatted(locale: locale))")
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                }
            }
            .font(.subheadline)
            .buttonStyle(.borderless)
        }
    }

    private func button(_ step: Money, @ViewBuilder label: () -> some View) -> some View {
        let sum = AmountStep.adding(step, to: text, locale: locale)
        return Button {
            if let sum { text = sum }
        } label: {
            label()
        }
        .accessibilityLabel("\(step.formatted(locale: locale)) 더하기")
        .disabled(sum == nil)
    }
}
