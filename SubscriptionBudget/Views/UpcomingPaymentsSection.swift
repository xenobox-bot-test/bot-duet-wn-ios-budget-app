import SwiftUI

struct UpcomingPaymentsSection: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    let upcoming: UpcomingPayments

    var body: some View {
        Section {
            if upcoming.payments.isEmpty {
                Text("7일 안에 결제할 구독이 없어요")
                    .foregroundStyle(Color.supporting)
            }
            ForEach(upcoming.payments) { payment in
                AdaptiveRow {
                    VStack(alignment: .leading) {
                        Text(payment.name)
                        Text("\(distance(to: payment)), \(day(payment.date))")
                            .font(.caption)
                            .foregroundStyle(Color.supporting)
                    }
                } trailing: {
                    Text(payment.money.formatted(locale: locale))
                }
                .accessibilityElement(children: .combine)
            }
            if upcoming.payments.count > 1, let totals = try? upcoming.totalsByCurrency() {
                LabeledContent("7일 합계", value: totals.formattedList(locale: locale))
                    .font(.headline)
            }
        } header: {
            Text("7일 안의 결제 (\(day(upcoming.firstDay))~\(day(upcoming.lastDay)))")
                .foregroundStyle(Color.supporting)
        }
    }

    private func distance(to payment: PlannedPayment) -> String {
        switch upcoming.daysUntil(payment, calendar: calendar) {
        case 0: "오늘"
        case 1: "내일"
        case let days: "\(days)일 뒤"
        }
    }

    private func day(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
                .month().day()
        )
    }
}
