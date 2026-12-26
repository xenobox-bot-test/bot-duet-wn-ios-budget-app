import SwiftUI

struct PaymentHistoryView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    let name: String
    let paid: PaidSoFar

    var body: some View {
        List {
            Section {
                AdaptiveRow {
                    Text("모두 \(paid.count)번")
                } trailing: {
                    Text(paid.totals.formattedList(locale: locale))
                }
                .accessibilityElement(children: .combine)
            } header: {
                Text(name)
                    .foregroundStyle(Color.supporting)
            } footer: {
                Text("등록한 금액과 결제일로 계산한 내역이에요.")
                    .foregroundStyle(Color.supporting)
            }
            switch history {
            case .success(let history):
                ForEach(history.years) { year in
                    Section {
                        ForEach(year.entries, content: row)
                    } header: {
                        Text("\(year.start.formatted(style.year())), \(year.totals.formattedList(locale: locale))")
                            .foregroundStyle(Color.supporting)
                    }
                }
            case .failure:
                Text("내역을 불러올 수 없어요")
                    .foregroundStyle(Color.warning)
            }
        }
        .navigationTitle("지난 결제")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var history: Result<PaymentHistory, Error> {
        Result { try PaymentHistory(newestFirst: paid.payments, calendar: calendar) }
    }

    private var style: Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
    }

    private func row(_ entry: PaymentHistory.Entry) -> some View {
        AdaptiveRow {
            VStack(alignment: .leading) {
                Text(entry.payment.date.formatted(style.month().day()))
                if let change = entry.change {
                    Text(sentence(for: change))
                        .font(.caption)
                        .foregroundStyle(Color.supporting)
                }
            }
        } trailing: {
            Text(entry.payment.money.formatted(locale: locale))
        }
        .accessibilityElement(children: .combine)
    }

    private func sentence(for change: Money) -> String {
        let amount = Money(minorUnits: abs(change.minorUnits), currency: change.currency)
            .formatted(locale: locale)
        return change.minorUnits > 0 ? "\(amount) 올랐어요" : "\(amount) 내렸어요"
    }
}
