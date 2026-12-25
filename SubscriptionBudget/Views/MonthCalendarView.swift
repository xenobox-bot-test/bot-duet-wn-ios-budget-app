import SwiftUI

struct MonthCalendarView: View {
    @Environment(\.calendar) private var calendar
    let plan: MonthlyPlan
    @Binding var selectedDay: Date?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(Array(MonthGrid.weekdaySymbols(calendar: calendar).enumerated()), id: \.offset) { item in
                Text(item.element)
                    .font(.caption)
                    .foregroundStyle(Color.supporting)
            }
            ForEach(Array(MonthGrid.cells(monthOf: plan.month, calendar: calendar).enumerated()), id: \.offset) { item in
                if let day = item.element {
                    dayButton(day)
                } else {
                    Color.clear.frame(height: 44)
                }
            }
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func dayButton(_ day: Date) -> some View {
        let count = plan.payments(on: day, calendar: calendar).count
        let isSelected = selectedDay.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        return Button {
            selectedDay = isSelected ? nil : day
        } label: {
            VStack(spacing: 4) {
                Text("\(calendar.component(.day, from: day))")
                    .font(.body)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                Circle()
                    .fill(count > 0 ? Color.accentColor : .clear)
                    .frame(width: 6, height: 6)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(isSelected ? Color.accentColor.opacity(0.2) : .clear, in: .rect(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(day, format: .dateTime.month().day()))
        .accessibilityValue(count > 0 ? "결제 \(count)건" : "결제 없음")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
