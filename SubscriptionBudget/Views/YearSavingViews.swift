import SwiftUI

struct YearSavingRow: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @AppStorage(MonthlyIncome.key) private var income = MonthlyIncome()
    @AppStorage(WonRates.key) private var rates = WonRates()
    let months: [YearSummary.Month]
    let today: Date

    var body: some View {
        if let saving = YearSaving(
            months: months, income: income, rates: rates, today: today, calendar: calendar
        ) {
            NavigationLink {
                YearSavingView(saving: saving)
            } label: {
                LabeledContent(
                    "\(saving.balance.yearTitle) (\(saving.months.count)달)",
                    value: saving.balance.amountText(locale: locale)
                )
            }
        }
    }
}

struct YearSavingView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    let saving: YearSaving

    var body: some View {
        List {
            Section {
                LabeledContent(
                    saving.balance.yearTitle, value: saving.balance.amountText(locale: locale)
                )
                .font(.headline)
            } footer: {
                Text(explanation)
                    .foregroundStyle(Color.supporting)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Section {
                ForEach(saving.months) { month in
                    LabeledContent(
                        name(of: month.start),
                        value: (month.balance.isOverspent ? "-" : "") + month.balance.amountText(locale: locale)
                    )
                    .foregroundStyle(month.balance.isOverspent ? Color.warning : Color.primary)
                }
            } header: {
                Text("월별")
                    .foregroundStyle(Color.supporting)
            }
        }
        .navigationTitle("1년에 모은 돈")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var explanation: String {
        let base = "끝난 달만 세고, 그달 수입에서 지출과 구독 결제를 뺐어요."
        return saving.monthsWithoutRates == 0
            ? base : "\(base) 환율이 없는 \(saving.monthsWithoutRates)달은 뺐어요."
    }

    private func name(of month: Date) -> String {
        month.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month()
        )
    }
}

private extension IncomeBalance {
    var yearTitle: String { isOverspent ? "수입보다 더 쓴 돈" : "수입에서 모은 돈" }

    func amountText(locale: Locale) -> String {
        let amount = difference.formatted(locale: locale)
        return isOverspent ? amount : "\(amount) (\(savedPercent)%)"
    }
}
