import SwiftData
import SwiftUI

struct WeekdaySpendingView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var expenses: [Expense]

    let period: Range<Date>

    var body: some View {
        let week = self.week
        List {
            if week.isEmpty {
                Text("이 해에는 기록이 없어요")
                    .foregroundStyle(Color.supporting)
            } else {
                Section {
                    ForEach(week) { weekday in
                        if weekday.expenseCount > 0 {
                            NavigationLink {
                                WeekdayRecordsView(weekday: weekday.number, period: period)
                            } label: {
                                row(weekday, in: week)
                            }
                        } else {
                            row(weekday, in: week)
                        }
                    }
                } footer: {
                    Text("구독 결제는 빼고, 지출로 적은 돈만 더했어요. 평균은 첫 기록이 있는 날부터 세요.")
                        .foregroundStyle(Color.supporting)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .navigationTitle("요일마다 쓴 돈")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var week: [WeekdaySpending] {
        let values = expenses.compactMap { try? $0.values(in: calendar) }
        return (try? WeekdaySpending.week(of: values, in: period, calendar: calendar)) ?? []
    }

    private func row(_ weekday: WeekdaySpending, in week: [WeekdaySpending]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            AdaptiveRow {
                Text("\(calendar.weekdayName(weekday.number, locale: locale)) \(weekday.expenseCount)건")
            } trailing: {
                AmountsText(amounts: weekday.totals)
            }
            if let share = WeekdaySpending.share(of: weekday, in: week) {
                ProgressView(value: share)
                    .accessibilityHidden(true)
            }
            if !weekday.averages.isEmpty {
                Text("하루 평균 \(weekday.averages.formattedList(locale: locale))")
                    .font(.caption)
                    .foregroundStyle(Color.supporting)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

extension Calendar {
    func weekdayName(_ number: Int, locale: Locale) -> String {
        var localized = self
        localized.locale = locale
        let names = localized.standaloneWeekdaySymbols
        return names.indices.contains(number - 1) ? names[number - 1] : ""
    }
}
