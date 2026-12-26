import SwiftUI

struct AmountsText: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let amounts: [Money]

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize, !amounts.isEmpty {
            ForEach(amounts, id: \.currency) { money in
                Text(money.formatted(locale: locale))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
        } else {
            Text(amounts.formattedList(locale: locale))
        }
    }
}
