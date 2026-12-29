import SwiftUI

struct YearAheadView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Binding var month: Date
    let ahead: YearAhead

    var body: some View {
        List {
            Section("다음 12달 합계") {
                ForEach(ahead.totals, id: \.currency) { Text($0.formatted(locale: locale)) }
            }
            Section {
                ForEach(ahead.months, id: \.month) { plan in
                    Button {
                        month = plan.month
                        dismiss()
                    } label: {
                        row(plan)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("달을 누르면 그 달의 결제를 보여 줘요")
                    .foregroundStyle(Color.supporting)
            }
        }
        .navigationTitle("앞으로 낼 구독료")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ plan: MonthlyPlan) -> some View {
        AdaptiveRow {
            VStack(alignment: .leading) {
                Text(name(of: plan.month))
                Text(detail(of: plan))
                    .font(.caption)
                    .foregroundStyle(Color.supporting)
            }
        } trailing: {
            Text(total(of: plan))
        }
        .contentShape(Rectangle())
    }

    private func detail(of plan: MonthlyPlan) -> String {
        guard !plan.payments.isEmpty else { return "결제 없음" }
        let count = "결제 \(plan.payments.count)건"
        return plan.month == ahead.costliestMonth ? "\(count), 가장 많이 내는 달" : count
    }

    private func total(of plan: MonthlyPlan) -> String {
        guard let totals = try? plan.totalsByCurrency() else { return "금액 확인 필요" }
        return totals.isEmpty ? Money.zero(.krw).formatted(locale: locale) : totals.formattedList(locale: locale)
    }

    private func name(of month: Date) -> String {
        month.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).year().month()
        )
    }
}
