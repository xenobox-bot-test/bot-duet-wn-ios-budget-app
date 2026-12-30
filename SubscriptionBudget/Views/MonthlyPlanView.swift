import SwiftData
import SwiftUI

struct MonthlyPlanView: View {
    private enum Layout: Hashable {
        case list
        case calendar
    }

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Query private var subscriptions: [RecurringSubscription]
    @Query private var expenses: [Expense]
    @State private var month = Date.now
    @State private var selectedDay: Date?
    @State private var layout = Layout.list
    @State private var editor: ExpenseEditor?
    @State private var subscriptionEditor: SubscriptionEditor?

    let today: Date

    var body: some View {
        NavigationStack {
            List {
                Section {
                    PeriodPicker(date: $month)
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
                        .foregroundStyle(Color.warning)
                }
            }
            .navigationTitle("월별 고정 지출")
            .toolbar {
                if let file = calendarFile {
                    ShareLink(item: file, preview: SharePreview("앞으로 1년의 결제일")) {
                        Label("캘린더로 보내기", systemImage: "calendar.badge.plus")
                    }
                }
            }
            .onChange(of: month) { selectedDay = nil }
            .expenseSheet($editor)
            .subscriptionSheet($subscriptionEditor)
        }
    }

    private var calendarFile: PaymentCalendarFile? {
        guard
            let planned = try? subscriptions.filter(\.hasPayments).map({ try $0.planned(in: calendar) })
        else { return nil }
        let payments = PaymentCalendar(subscriptions: planned, from: today, calendar: calendar)
        guard !payments.payments.isEmpty else { return nil }
        return PaymentCalendarFile { [calendar, locale] in
            payments.text(writtenAt: .now, calendar: calendar, locale: locale)
        }
    }

    private var plan: Result<MonthlyPlan, Error> {
        Result {
            MonthlyPlan(
                subscriptions: try subscriptions.filter(\.hasPayments).map { try $0.planned(in: calendar) },
                monthOf: month,
                calendar: calendar
            )
        }
    }

    @ViewBuilder
    private func content(for plan: MonthlyPlan) -> some View {
        Section("합계") {
            if let totals = try? plan.totalsByCurrency() {
                if totals.isEmpty {
                    Text(Money.zero(.krw).formatted(locale: locale))
                }
                ForEach(totals, id: \.currency) { Text($0.formatted(locale: locale)) }
                WonTotalLink(totals: totals)
                if !plan.payments.isEmpty {
                    remaining(in: plan)
                }
            } else {
                Text("합계를 계산할 수 없어요")
                    .foregroundStyle(Color.warning)
            }
        }
        if layout == .calendar {
            let expensesByDay = expensesByDay
            Section {
                MonthCalendarView(
                    plan: plan,
                    expenseTotals: expensesByDay.mapValues { total(of: $0) },
                    selectedDay: $selectedDay
                )
                CalendarLegend()
            }
            paymentSection(visiblePayments(in: plan))
            if let selectedDay {
                expenseSection(
                    expensesByDay[calendar.component(.day, from: selectedDay)] ?? [],
                    on: selectedDay
                )
            }
        } else if let remaining = plan.remainingPayments(from: today, calendar: calendar), !plan.payments.isEmpty {
            let past = plan.pastPayments(before: today, calendar: calendar)
            if !remaining.isEmpty {
                paymentSection(remaining, titled: "오늘부터 낼 결제")
            }
            if !past.isEmpty {
                paymentSection(past, titled: "이미 지난 결제")
            }
        } else {
            paymentSection(plan.payments)
        }
        if layout == .list, let longCycles, !longCycles.payments.isEmpty {
            LongCyclePaymentsSection(upcoming: longCycles, open: openSubscription)
        }
        if layout == .list, let yearAhead, !yearAhead.totals.isEmpty {
            Section {
                NavigationLink("다음 12달 구독료 보기") {
                    YearAheadView(month: $month, ahead: yearAhead)
                }
            }
        }
    }

    private var yearAhead: YearAhead? {
        guard
            let planned = try? subscriptions.filter(\.hasPayments).map({ try $0.planned(in: calendar) })
        else { return nil }
        return try? YearAhead(subscriptions: planned, after: today, calendar: calendar)
    }

    private var longCycles: LongCyclePayments? {
        guard
            calendar.isDate(month, equalTo: today, toGranularity: .month),
            let planned = try? subscriptions.filter(\.isActive).map({ try $0.planned(in: calendar) })
        else { return nil }
        return LongCyclePayments(subscriptions: planned, after: today, calendar: calendar)
    }

    @ViewBuilder
    private func remaining(in plan: MonthlyPlan) -> some View {
        if let payments = plan.remainingPayments(from: today, calendar: calendar) {
            if payments.isEmpty {
                Text("이번 달 결제는 모두 지났어요")
                    .foregroundStyle(Color.supporting)
            } else if let totals = try? SpendingCalculator.totalsByCurrency(of: payments.map(\.money)) {
                LabeledContent(
                    "오늘부터 낼 돈 \(payments.count)건",
                    value: totals.formattedList(locale: locale)
                )
            }
        }
    }

    private var expensesByDay: [Int: [Expense]] {
        let records = try? MonthRecords(
            expenses: expenses, subscriptions: [], monthOf: month, calendar: calendar
        )
        return records?.expensesByDay(calendar: calendar) ?? [:]
    }

    private func total(of expenses: [Expense]) -> [Money] {
        (try? SpendingCalculator.totalsByCurrency(of: expenses.map { try $0.money() })) ?? []
    }

    private func edit(_ expense: Expense) {
        guard let draft = try? ExpenseDraft(expense: expense, calendar: calendar, locale: locale) else {
            return
        }
        editor = ExpenseEditor(draft: draft, expense: expense)
    }

    private func openSubscription(paying payment: PlannedPayment) {
        subscriptionEditor = SubscriptionEditor(
            paying: payment,
            among: subscriptions,
            calendar: calendar,
            locale: locale
        )
    }

    private func expenseSection(_ expenses: [Expense], on day: Date) -> some View {
        Section {
            if expenses.isEmpty {
                Text("이 날에는 지출이 없어요")
                    .foregroundStyle(Color.supporting)
            }
            ForEach(expenses) { expense in
                Button {
                    edit(expense)
                } label: {
                    ExpenseRow(expense: expense)
                }
                .buttonStyle(.plain)
            }
            Button("이 날에 지출 추가", systemImage: "plus") {
                editor = ExpenseEditor(draft: ExpenseDraft(today: day))
            }
        } header: {
            Text(
                expenses.isEmpty
                    ? "지출"
                    : "지출 \(expenses.count)건, \(total(of: expenses).formattedList(locale: locale))"
            )
            .foregroundStyle(Color.supporting)
        }
    }

    private func paymentSection(
        _ payments: [PlannedPayment],
        titled title: String = "결제 예정"
    ) -> some View {
        Section(title) {
            if payments.isEmpty {
                Text("예정된 결제가 없어요")
                    .foregroundStyle(Color.supporting)
            }
            ForEach(payments) { payment in
                LabeledContent {
                    Text(payment.money.formatted(locale: locale))
                } label: {
                    Text(payment.name)
                    Text(payment.date, format: .dateTime.month().day().weekday())
                }
                .opensSubscription { openSubscription(paying: payment) }
            }
        }
    }

    private func visiblePayments(in plan: MonthlyPlan) -> [PlannedPayment] {
        guard layout == .calendar, let selectedDay else { return plan.payments }
        return plan.payments(on: selectedDay, calendar: calendar)
    }
}
