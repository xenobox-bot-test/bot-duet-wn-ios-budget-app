import SwiftUI

struct InstalmentRows: View {
    @Environment(\.locale) private var locale
    @Binding var count: Int

    let amount: Money?

    var body: some View {
        Picker("할부", selection: $count) {
            ForEach(ExpenseDraft.instalmentChoices, id: \.self) {
                Text($0 == 1 ? "일시불" : "\($0)개월")
            }
        }
        if count > 1, let amount, amount.minorUnits >= count {
            Text(explanation(of: amount.split(into: count)))
                .font(.footnote)
                .foregroundStyle(Color.supporting)
        }
    }

    private func explanation(of shares: [Money]) -> String {
        let first = shares[0].formatted(locale: locale)
        let next = shares[1].formatted(locale: locale)
        return first == next
            ? "\(count)달 동안 한 달에 \(next)씩 적어요"
            : "첫 달에 \(first), 다음 달부터 \(next)씩 적어요"
    }
}
