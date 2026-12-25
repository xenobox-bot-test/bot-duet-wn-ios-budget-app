import SwiftUI

struct MonthComparisonRow: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    let comparison: MonthComparison

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(comparison.differences, id: \.currency) { difference in
                Text(sentence(for: difference))
            }
        }
        .font(.subheadline)
        .foregroundStyle(Color.supporting)
        .accessibilityElement(children: .combine)
    }

    private func sentence(for difference: Money) -> String {
        let amount = Money(minorUnits: abs(difference.minorUnits), currency: difference.currency)
            .formatted(locale: locale)
        return switch difference.minorUnits {
        case 0: "\(difference.currency.rawValue)로 쓴 돈은 \(period)\(comparison.lastDay == nil ? "에" : "") 쓴 만큼이에요"
        case ..<0: "\(period)보다 \(amount) 덜 썼어요"
        default: "\(period)보다 \(amount) 더 썼어요"
        }
    }

    private var period: String {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month()
        guard let lastDay = comparison.lastDay else {
            return comparison.previousMonth.formatted(style)
        }
        return "\(lastDay.formatted(style.day()))까지"
    }
}
