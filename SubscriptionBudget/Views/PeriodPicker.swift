import SwiftUI

struct PeriodPicker: View {
    enum Unit {
        case month
        case year
    }

    @Environment(\.calendar) private var calendar
    @Binding var date: Date
    var unit = Unit.month

    var body: some View {
        HStack {
            button("이전 \(name)", systemImage: "chevron.left", step: -1)
            Spacer()
            VStack(spacing: 0) {
                Text(date, format: style)
                    .font(.headline)
                if !isCurrent {
                    Button {
                        date = .now
                    } label: {
                        Text(unit == .month ? "이번 달로" : "올해로")
                            .font(.subheadline)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                }
            }
            Spacer()
            button("다음 \(name)", systemImage: "chevron.right", step: 1)
        }
        .buttonStyle(.borderless)
    }

    private var isCurrent: Bool {
        calendar.isDate(date, equalTo: .now, toGranularity: unit == .month ? .month : .year)
    }

    private var style: Date.FormatStyle {
        unit == .month ? .dateTime.year().month() : .dateTime.year()
    }

    private var name: String {
        unit == .month ? "달" : "해"
    }

    private func button(_ title: String, systemImage: String, step: Int) -> some View {
        Button {
            move(by: step)
        } label: {
            Label(title, systemImage: systemImage)
                .labelStyle(.iconOnly)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
    }

    private func move(by value: Int) {
        let component: Calendar.Component = unit == .month ? .month : .year
        guard
            let start = calendar.dateInterval(of: component, for: date)?.start,
            let moved = calendar.date(byAdding: component, value: value, to: start)
        else { return }
        date = moved
    }
}
