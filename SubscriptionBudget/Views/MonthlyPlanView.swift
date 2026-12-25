import SwiftData
import SwiftUI

struct MonthlyPlanView: View {
    private enum Layout: Hashable {
        case list
        case calendar
    }

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query(filter: #Predicate<RecurringSubscription> { $0.isActive })
    private var subscriptions: [RecurringSubscription]
    @State private var month = Date.now
    @State private var selectedDay: Date?
    @State private var layout = Layout.list

    var body: some View {
        NavigationStack {
            List {
                Section {
                    monthPicker
                    Picker("보기", selection: $layout) {
                        Text("리스트").tag(Layout.list)
                        Text("캘린더").tag(Layout.calendar)
                    }
                    .pickerStyle(.segmented)
                }
                switch plan {
                case .success(let plan):
                    content(for: plan)
                case .failure:
                    Text("결제 일정을 계산할 수 없어요")
                        .foregroundStyle(.red)
                }
            }
            .navigationTitle("월별 고정 지출")
        }
    }

    private var plan: Result<MonthlyPlan, Error> {
        Result {
            MonthlyPlan(
                subscriptions: try subscriptions.map { try $0.planned() },
                monthOf: month,
                calendar: calendar
            )
        }
    }

    private var monthPicker: some View {
        HStack {
            Button("이전 달", systemImage: "chevron.left") { moveMonth(by: -1) }
            Spacer()
            Text(month, format: .dateTime.year().month())
                .font(.headline)
            Spacer()
            Button("다음 달", systemImage: "chevron.right") { moveMonth(by: 1) }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }

    @ViewBuilder
    private func content(for plan: MonthlyPlan) -> some View {
        Section("합계") {
            if let totals = try? plan.totalsByCurrency() {
                if totals.isEmpty {
                    Text(Money.zero(.krw).formatted(locale: locale))
                }
                ForEach(totals, id: \.currency) { Text($0.formatted(locale: locale)) }
            } else {
                Text("합계를 계산할 수 없어요")
                    .foregroundStyle(.red)
            }
        }
        if layout == .calendar {
            Section {
                MonthCalendarView(plan: plan, selectedDay: $selectedDay)
            }
        }
        paymentSection(visiblePayments(in: plan))
    }

    private func paymentSection(_ payments: [PlannedPayment]) -> some View {
        Section("결제 예정") {
            if payments.isEmpty {
                Text("예정된 결제가 없어요")
                    .foregroundStyle(.secondary)
            }
            ForEach(payments) { payment in
                LabeledContent {
                    Text(payment.money.formatted(locale: locale))
                } label: {
                    Text(payment.name)
                    Text(payment.date, format: .dateTime.month().day().weekday())
                }
            }
        }
    }

    private func visiblePayments(in plan: MonthlyPlan) -> [PlannedPayment] {
        guard layout == .calendar, let selectedDay else { return plan.payments }
        return plan.payments(on: selectedDay, calendar: calendar)
    }

    private func moveMonth(by value: Int) {
        guard
            let start = calendar.dateInterval(of: .month, for: month)?.start,
            let moved = calendar.date(byAdding: .month, value: value, to: start)
        else { return }
        month = moved
        selectedDay = nil
    }
}
