import Charts
import SwiftData
import SwiftUI

struct MonthPaceView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]
    @Query private var subscriptions: [RecurringSubscription]
    @State private var chosenCurrency: Currency?
    @State private var chosenDay: Int?

    let month: Date
    let today: Date

    var body: some View {
        List {
            if let pace, let series = series(in: pace) {
                let day = min(chosenDay ?? pace.dayCount, pace.dayCount)
                content(of: series, on: day, in: pace)
                changes(in: series.currency, through: day)
            } else {
                Text("비교할 기록이 없어요")
                    .foregroundStyle(Color.supporting)
            }
        }
        .navigationTitle("날마다 비교")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var pace: MonthPace? {
        makePace(of: nil)
    }

    private func makePace(of category: SpendingCategory?) -> MonthPace? {
        let margin = 65.0 * 24 * 60 * 60
        return try? MonthPace(
            expenses: expenses
                .filter {
                    abs($0.spentAt.timeIntervalSince(month)) < margin
                        && (category == nil || $0.category == category)
                }
                .map { try $0.datedAmount(in: calendar) },
            subscriptions: subscriptions.filter(\.hasPayments).map { try $0.planned(in: calendar) },
            category: category,
            monthOf: month,
            today: today,
            calendar: calendar
        )
    }

    private func series(in pace: MonthPace) -> MonthPace.Series? {
        pace.series.first { $0.currency == chosenCurrency } ?? pace.series.first
    }

    @ViewBuilder
    private func changes(in currency: Currency, through day: Int) -> some View {
        let paces: [SpendingCategory: MonthPace] = SpendingCategory.allCases
            .reduce(into: [:]) { $0[$1] = makePace(of: $1) }
        let changes = CategoryChange.all(in: paces, currency: currency, through: day)
        if !changes.isEmpty {
            Section {
                ForEach(changes) { change in
                    NavigationLink {
                        CategoryRecordsView(category: change.category, month: month, today: today)
                    } label: {
                        AdaptiveRow {
                            HStack {
                                CategoryIcon(category: change.category)
                                Text(change.category.displayName)
                            }
                        } trailing: {
                            Text(change.sentence(locale: locale))
                        }
                    }
                }
            } header: {
                Text("분류별로 달라진 돈")
                    .foregroundStyle(Color.supporting)
            }
        }
    }

    private func content(of series: MonthPace.Series, on day: Int, in pace: MonthPace) -> some View {
        Section {
            if pace.series.count > 1 {
                Picker("통화", selection: Binding(get: { series.currency }, set: { chosenCurrency = $0 })) {
                    ForEach(pace.series) { Text($0.currency.rawValue).tag($0.currency) }
                }
                .pickerStyle(.segmented)
            }
            HStack {
                step("이전 날", systemImage: "chevron.left", to: day - 1, in: pace)
                Spacer()
                Text("\(day)일까지 쓴 돈")
                    .font(.headline)
                Spacer()
                step("다음 날", systemImage: "chevron.right", to: day + 1, in: pace)
            }
            .buttonStyle(.borderless)
            VStack(alignment: .leading, spacing: 4) {
                amount(name(of: pace.month), .expenseSeries, series.current(through: day))
                amount(name(of: pace.previousMonth), .supporting, series.previous(through: day))
            }
            .accessibilityElement(children: .combine)
            chart(of: series, on: day)
        }
    }

    private func step(_ title: String, systemImage: String, to day: Int, in pace: MonthPace) -> some View {
        Button {
            chosenDay = day
        } label: {
            Label(title, systemImage: systemImage)
                .labelStyle(.iconOnly)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .disabled(day < 1 || day > pace.dayCount)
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

    private func chart(of series: MonthPace.Series, on day: Int) -> some View {
        Chart {
            line(series.previous, named: "지난달", .supporting, dash: [4, 4])
            line(series.current, named: "이 달", .expenseSeries, dash: [])
            RuleMark(x: .value("날", day))
                .foregroundStyle(Color.primary.opacity(0.3))
                .accessibilityHidden(true)
        }
        .chartXScale(domain: 1...31)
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
            AxisMarks(values: [1, 10, 20, 31]) { value in
                AxisValueLabel {
                    if let day = value.as(Int.self) {
                        Text("\(day)").foregroundStyle(Color.supporting)
                    }
                }
            }
        }
        .frame(height: 200)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("이 달과 지난달에 날마다 쌓인 돈")
        .accessibilityValue(
            "\(day)일까지 이 달 \(series.current(through: day).formatted(locale: locale)), "
                + "지난달 \(series.previous(through: day).formatted(locale: locale))"
        )
        .accessibilityAddTraits(.isImage)
    }

    private func line(_ amounts: [Money], named name: String, _ color: Color, dash: [CGFloat]) -> some ChartContent {
        ForEach(Array(amounts.enumerated()), id: \.offset) { index, money in
            LineMark(
                x: .value("날", index + 1),
                y: .value("금액", NSDecimalNumber(decimal: money.amount).doubleValue),
                series: .value("달", name)
            )
            .interpolationMethod(.stepEnd)
            .foregroundStyle(color)
            .lineStyle(StrokeStyle(lineWidth: 2, dash: dash))
            .accessibilityHidden(true)
        }
    }

    private func name(of month: Date) -> String {
        month.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).year().month()
        )
    }
}
