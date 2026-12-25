import Charts
import SwiftUI

struct SpendingTrendView: View {
    @Environment(\.locale) private var locale
    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var chosenCurrency: Currency?
    @State private var chosenMonth: Date?

    let trend: SpendingTrend

    var body: some View {
        if let currency {
            if trend.currencies.count > 1 {
                Picker("통화", selection: Binding(get: { currency }, set: { chosenCurrency = $0 })) {
                    ForEach(trend.currencies, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
            }
            if let month = selectedMonth {
                details(of: month, in: currency)
            }
            chart(in: currency)
            if dynamicTypeSize.isAccessibilitySize {
                ForEach(trend.months.filter { $0.id != selectedMonth?.id }) { month in
                    details(of: month, in: currency)
                }
            }
        }
    }

    private var currency: Currency? {
        chosenCurrency.flatMap { trend.currencies.contains($0) ? $0 : nil } ?? trend.currencies.first
    }

    private var selectedMonth: SpendingTrend.Month? {
        trend.months.first { $0.start == chosenMonth } ?? trend.months.last
    }

    private func details(of month: SpendingTrend.Month, in currency: Currency) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(month.start, format: .dateTime.year().month())
                .font(.subheadline.bold())
            amount("지출", .expenseSeries, month.expenses(in: currency))
            amount("구독", .subscriptionSeries, month.subscriptions(in: currency))
        }
        .accessibilityElement(children: .combine)
    }

    private func amount(_ title: String, _ color: Color, _ money: Money) -> some View {
        AdaptiveRow {
            HStack {
                RoundedRectangle(cornerRadius: 3)
                    .fill(color)
                    .frame(width: 12, height: 12)
                    .accessibilityHidden(true)
                Text(title)
            }
        } trailing: {
            Text(money.formatted(locale: locale))
        }
        .font(.subheadline)
    }

    private func chart(in currency: Currency) -> some View {
        Chart {
            if let selectedMonth {
                RectangleMark(x: .value("달", name(of: selectedMonth)))
                    .foregroundStyle(Color.primary.opacity(0.08))
                    .accessibilityHidden(true)
            }
            ForEach(trend.months) { month in
                bar(month, .expenseSeries, month.expenses(in: currency))
                bar(month, .subscriptionSeries, month.subscriptions(in: currency))
            }
        }
        .chartXScale(domain: trend.months.map(name))
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let amount = value.as(Double.self) {
                        Text(amount, format: .number.notation(.compactName))
                            .foregroundStyle(Color.supporting)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let name = value.as(String.self) {
                        Text(name).foregroundStyle(Color.supporting)
                    }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                if let plotFrame = proxy.plotFrame {
                    monthButtons(in: currency)
                        .frame(width: geometry[plotFrame].width, height: geometry.size.height)
                        .offset(x: geometry[plotFrame].minX)
                }
            }
        }
        .frame(height: 180)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.vertical, 4)
    }

    private func bar(_ month: SpendingTrend.Month, _ color: Color, _ money: Money) -> some ChartContent {
        BarMark(
            x: .value("달", name(of: month)),
            y: .value("금액", NSDecimalNumber(decimal: money.amount).doubleValue),
            width: .fixed(24)
        )
        .foregroundStyle(color)
        .accessibilityHidden(true)
    }

    private func monthButtons(in currency: Currency) -> some View {
        HStack(spacing: 0) {
            ForEach(trend.months) { month in
                Button {
                    chosenMonth = month.start
                } label: {
                    Color.clear.contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chart-month")
                .accessibilityLabel(Text(month.start, format: .dateTime.year().month()))
                .accessibilityValue(
                    "지출 \(month.expenses(in: currency).formatted(locale: locale)), "
                        + "구독 \(month.subscriptions(in: currency).formatted(locale: locale))"
                )
                .accessibilityAddTraits(month.id == selectedMonth?.id ? .isSelected : [])
            }
        }
    }

    private func name(of month: SpendingTrend.Month) -> String {
        month.start.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month()
        )
    }
}
