import SwiftUI

struct MonthComparisonRow: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    let comparison: MonthComparison

    var body: some View {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month()
        ComparisonRow(
            whole: comparison.previousMonth.formatted(style),
            lastDay: comparison.lastDay?.formatted(style.day()),
            differences: comparison.differences
        )
    }
}

struct YearComparisonRow: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    let comparison: YearComparison

    var body: some View {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).year()
        ComparisonRow(
            whole: comparison.previousYear.formatted(style),
            lastDay: comparison.lastDay?.formatted(style.month().day()),
            differences: comparison.differences
        )
    }
}

struct WeekComparisonRow: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    let spending: WeekSpending
    let isThisWeek: Bool

    var body: some View {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        ComparisonRow(
            whole: isThisWeek ? "지난주" : "그 전주",
            lastDay: spending.lastDay.map { "지난주 \($0.formatted(style.weekday(.wide)))" },
            differences: spending.differences
        )
    }
}

private struct ComparisonRow: View {
    @Environment(\.locale) private var locale

    let whole: String
    let lastDay: String?
    let differences: [Money]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(differences, id: \.currency) { difference in
                Text(sentence(for: difference))
            }
        }
        .font(.subheadline)
        .foregroundStyle(Color.supporting)
        .accessibilityElement(children: .combine)
    }

    private func sentence(for difference: Money) -> String {
        let period = lastDay.map { "\($0)까지" } ?? whole
        let amount = Money(minorUnits: abs(difference.minorUnits), currency: difference.currency)
            .formatted(locale: locale)
        return switch difference.minorUnits {
        case 0: "\(difference.currency.rawValue)로 쓴 돈은 \(period)\(lastDay == nil ? "에" : "") 쓴 만큼이에요"
        case ..<0: "\(period)보다 \(amount) 덜 썼어요"
        default: "\(period)보다 \(amount) 더 썼어요"
        }
    }
}
