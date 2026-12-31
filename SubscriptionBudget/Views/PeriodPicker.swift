import SwiftUI

struct PeriodPicker: View {
    enum Unit {
        case day
        case week
        case month
        case year
    }

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var date: Date
    var unit = Unit.month

    var body: some View {
        HStack {
            button("이전 \(name)", systemImage: "chevron.left", step: -1)
            Spacer()
            VStack(spacing: 0) {
                Menu {
                    ForEach(recent, id: \.self) { start in
                        Button {
                            date = start
                        } label: {
                            if calendar.isDate(start, equalTo: date, toGranularity: component) {
                                Label(title(of: start), systemImage: "checkmark")
                            } else {
                                Text(title(of: start))
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(title(of: date))
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        if !dynamicTypeSize.isAccessibilitySize {
                            Image(systemName: "chevron.down")
                                .font(.caption)
                                .accessibilityHidden(true)
                        }
                    }
                    .foregroundStyle(Color.primary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityHint("다른 \(name) 고르기")
                if !isCurrent {
                    Button {
                        date = .now
                    } label: {
                        Text(wayBack)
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
        calendar.isDate(date, equalTo: .now, toGranularity: component)
    }

    private var component: Calendar.Component {
        switch unit {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
    }

    private var wayBack: String {
        switch unit {
        case .day: "오늘로"
        case .week: "이번 주로"
        case .month: "이번 달로"
        case .year: "올해로"
        }
    }

    private var recent: [Date] {
        RecentPeriods.starts(
            of: component,
            endingAt: .now,
            count: recentCount,
            calendar: calendar
        )
    }

    private var recentCount: Int {
        switch unit {
        case .day: 7
        case .week: 8
        case .month: 12
        case .year: 5
        }
    }

    private func title(of date: Date) -> String {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        switch unit {
        case .day:
            return date.formatted(style.month().day().weekday())
        case .week:
            guard
                let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start,
                let last = calendar.date(byAdding: .day, value: 6, to: start)
            else { return "" }
            return "\(start.formatted(style.month().day())) ~ \(last.formatted(style.month().day()))"
        case .month:
            return date.formatted(style.year().month())
        case .year:
            return date.formatted(style.year())
        }
    }

    private var name: String {
        switch unit {
        case .day: "날"
        case .week: "주"
        case .month: "달"
        case .year: "해"
        }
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
        guard
            let start = calendar.dateInterval(of: component, for: date)?.start,
            let moved = calendar.date(byAdding: component, value: value, to: start)
        else { return }
        date = moved
    }
}
