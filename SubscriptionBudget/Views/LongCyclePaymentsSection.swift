import SwiftUI

struct LongCyclePaymentsSection: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    let upcoming: LongCyclePayments
    let open: (PlannedPayment) -> Void

    var body: some View {
        Section {
            ForEach(upcoming.payments) { item in
                AdaptiveRow {
                    VStack(alignment: .leading) {
                        Text(item.payment.name)
                        Text("\(day(item.payment.date)), \(item.distance.displayText), \(item.cycle.displayName)")
                            .font(.caption)
                            .foregroundStyle(Color.supporting)
                    }
                } trailing: {
                    Text(item.payment.money.formatted(locale: locale))
                }
                .opensSubscription { open(item.payment) }
            }
            if upcoming.payments.count > 1, let totals = try? upcoming.totalsByCurrency() {
                LabeledContent("합계", value: totals.formattedList(locale: locale))
                    .font(.headline)
            }
        } header: {
            Text("매달 내지 않는 결제 (앞으로 석 달)")
                .foregroundStyle(Color.supporting)
        }
    }

    private func day(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
                .month().day()
        )
    }
}
