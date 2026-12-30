import SwiftUI

struct MonthCalendarView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    let plan: MonthlyPlan
    let expenseTotals: [Int: [Money]]
    @Binding var selectedDay: Date?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    var body: some View {
        let shades = DayShades.shades(of: expenseTotals)
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(Array(MonthGrid.weekdaySymbols(calendar: calendar).enumerated()), id: \.offset) { item in
                Text(item.element)
                    .font(.caption)
                    .foregroundStyle(Color.supporting)
            }
            ForEach(Array(MonthGrid.cells(monthOf: plan.month, calendar: calendar).enumerated()), id: \.offset) { item in
                if let day = item.element {
                    dayButton(day, shade: shades[calendar.component(.day, from: day)] ?? 0)
                } else {
                    Color.clear.frame(height: 44)
                }
            }
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func dayButton(_ day: Date, shade: Int) -> some View {
        let count = plan.payments(on: day, calendar: calendar).count
        let number = calendar.component(.day, from: day)
        let spent = expenseTotals[number] ?? []
        let isToday = calendar.isDateInToday(day)
        let isSelected = selectedDay.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        return Button {
            selectedDay = isSelected ? nil : day
        } label: {
            VStack(spacing: 4) {
                Text("\(number)")
                    .font(isToday ? .body.bold() : .body)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                HStack(spacing: 3) {
                    if count > 0 { dot(.subscriptionSeries) }
                    if !spent.isEmpty { dot(.expenseSeries) }
                }
                .frame(height: 6)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                isSelected ? Color.accentColor.opacity(0.2) : Color.expenseSeries.opacity(Double(shade) * 0.08),
                in: .rect(cornerRadius: 8)
            )
            .overlay {
                if isToday || isSelected {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(isSelected ? Color.accentColor : Color.supporting, lineWidth: isSelected ? 2 : 1)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel(label(of: day, isToday: isToday))
        .accessibilityValue(value(payments: count, spent: spent))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func label(of day: Date, isToday: Bool) -> String {
        let date = day.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month().day()
        )
        return isToday ? "\(date), 오늘" : date
    }

    private func dot(_ color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: 6, height: 6)
    }

    private func value(payments count: Int, spent: [Money]) -> String {
        let payments = count > 0 ? "결제 \(count)건" : "결제 없음"
        return spent.isEmpty ? payments : "\(payments), 지출 \(spent.formattedList(locale: locale))"
    }
}

struct CalendarLegend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 16) {
                item("구독 결제", .subscriptionSeries)
                item("지출", .expenseSeries)
            }
            Text("많이 쓴 날일수록 칸이 진해요")
        }
        .font(.caption)
        .foregroundStyle(Color.supporting)
    }

    private func item(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(title)
        }
    }
}
