import SwiftData
import SwiftUI

struct SubscriptionFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.reminderCenter) private var reminderCenter
    @AppStorage(WonRates.key) private var rates = WonRates()
    @State private var draft: SubscriptionDraft
    @State private var savedDraft: SubscriptionDraft
    @State private var rewritesHistory = false
    @State private var isTrial = false
    @State private var needsReminderPermission = false
    @State private var sameNameWarning: String?
    @State private var errorMessage: String?
    @State private var paid: PaidSoFar?
    @State private var recentTags: [String] = []

    private let subscription: RecurringSubscription?

    init(draft: SubscriptionDraft, subscription: RecurringSubscription? = nil) {
        _draft = State(initialValue: draft)
        _savedDraft = State(initialValue: draft)
        self.subscription = subscription
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("구독") {
                    TextField("이름", text: $draft.name)
                    TextField("금액", text: $draft.amountText)
                        .keyboardType(draft.currency.fractionDigits == 0 ? .numberPad : .decimalPad)
                    if let sameNameWarning {
                        WarningRow(text: sameNameWarning, isUrgent: false, systemImage: "doc.on.doc")
                    }
                    Picker("통화", selection: $draft.currency) {
                        ForEach(Currency.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    Picker("분류", selection: $draft.category) {
                        ForEach(SpendingCategory.allCases, id: \.self) { Text($0.displayName) }
                    }
                }
                Section {
                    Picker("주기", selection: $draft.billingCycle) {
                        ForEach(BillingCycle.allCases, id: \.self) { Text($0.displayName) }
                    }
                    if subscription == nil {
                        Toggle("무료 체험 중", isOn: $isTrial)
                    }
                    if isTrial {
                        DatePicker("첫 결제일", selection: $draft.startedAt, in: tomorrow..., displayedComponents: .date)
                    } else {
                        DatePicker("시작일", selection: $draft.startedAt, displayedComponents: .date)
                        DatePicker("다음 결제일", selection: $draft.nextRenewalAt, displayedComponents: .date)
                        Toggle("사용 중", isOn: $draft.isActive)
                        if let lastDay = draft.lastDay {
                            DatePicker(
                                "마지막 이용일",
                                selection: Binding(get: { lastDay }, set: { draft.lastDay = $0 }),
                                displayedComponents: .date
                            )
                        }
                    }
                } header: {
                    Text("결제")
                } footer: {
                    if let yearlyCost {
                        Text("1년 비용: \(yearlyCost.formatted(locale: locale))\(wonText(for: yearlyCost))")
                            .foregroundStyle(Color.supporting)
                    } else if draft.lastDay != nil {
                        Text("마지막 이용일까지의 결제만 세요.")
                            .foregroundStyle(Color.supporting)
                    }
                }
                if let subscription, let paid, paid.count > 0 {
                    Section {
                        NavigationLink {
                            PaymentHistoryView(name: subscription.name, paid: paid)
                        } label: {
                            AdaptiveRow {
                                Text("지난 결제 \(paid.count)번")
                            } trailing: {
                                Text(paid.totals.formattedList(locale: locale))
                                    .foregroundStyle(Color.supporting)
                            }
                        }
                    }
                }
                Section {
                    Picker("결제 알림", selection: $draft.reminder) {
                        Text("끄기").tag(ReminderTiming?.none)
                        ForEach(ReminderTiming.allCases, id: \.self) { timing in
                            Text(timing.displayName).tag(ReminderTiming?.some(timing))
                        }
                    }
                    if let timing = draft.reminderBeforeFirstPayment(today: .now, calendar: calendar) {
                        Button {
                            draft.reminder = timing
                        } label: {
                            Label("첫 결제 알림 받기 (\(timing.displayName))", systemImage: "bell.badge")
                        }
                    }
                    if needsReminderPermission {
                        Text("이 앱의 알림이 꺼져 있어요. 설정 앱에서 알림을 허용한 뒤 다시 골라 주세요.")
                            .font(.footnote)
                            .foregroundStyle(Color.warning)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Section {
                    TextField("메모", text: $draft.note, axis: .vertical)
                    NoteLinkRows(note: draft.note)
                    TagRows(note: $draft.note, recent: recentTags)
                    SplitAmountRows(text: $draft.amountText, title: draft.name, currency: draft.currency)
                }
                if subscription != nil {
                    HistoryRewriteSection(
                        rewritesHistory: $rewritesHistory,
                        keepingExplanation: "금액, 통화, 분류, 주기, 결제일을 바꾸면 이번 달부터 적용하고 지난달까지는 그대로 둬요.",
                        rewritingExplanation: "지난달까지의 모든 결제도 지금 입력한 값으로 다시 계산해요."
                    )
                }
                if let charge, charge.cycle != .yearly {
                    Section {
                        NavigationLink("1년 요금제와 비교하기") {
                            YearlyPlanView(charge: charge)
                        }
                    }
                }
                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(Color.warning)
                }
            }
            .onChange(of: draft.name, findSameName)
            .onChange(of: isTrial, changeTrial)
            .onChange(of: draft.isActive) { draft.suggestLastDay(today: .now) }
            .onChange(of: draft.startedAt, suggestRenewal)
            .onChange(of: draft.billingCycle, suggestRenewal)
            .onChange(of: draft.reminder) { previous, reminder in
                if previous == nil, reminder != nil { requestReminderPermission() }
            }
            .task { await checkReminderPermission() }
            .onAppear {
                loadPaidSoFar()
                recentTags = (try? RecentTags(context: modelContext).fromSubscriptions()) ?? []
            }
            .navigationTitle(subscription == nil ? "구독 추가" : "구독 편집")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장", action: save)
                }
            }
        }
        .interactiveDismissDisabled(draft != savedDraft)
    }

    private var yearlyCost: Money? {
        try? charge?.yearlyCost()
    }

    private var charge: RecurringCharge? {
        guard
            draft.isActive,
            let money = AmountParser.parse(draft.amountText, currency: draft.currency, locale: locale),
            money.minorUnits > 0
        else { return nil }
        return RecurringCharge(money: money, cycle: draft.billingCycle)
    }

    private func wonText(for money: Money) -> String {
        rates.won(for: money).map { ", 약 \($0.formatted(locale: locale))" } ?? ""
    }

    private func loadPaidSoFar() {
        guard let planned = try? subscription?.planned(in: calendar) else { return }
        paid = try? PaidSoFar(planned, today: .now, calendar: calendar)
    }

    private func findSameName() {
        guard subscription == nil else { return }
        let same = (try? SubscriptionStore(context: modelContext).subscriptions(named: draft.name)) ?? []
        if same.contains(where: \.isActive) {
            sameNameWarning = "같은 이름의 구독을 이미 쓰고 있어요"
        } else if !same.isEmpty {
            sameNameWarning = "같은 이름의 구독을 중지해 뒀어요. 목록에서 오른쪽으로 밀면 다시 시작할 수 있어요"
        } else {
            sameNameWarning = nil
        }
    }

    private var tomorrow: Date {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now)) ?? .now
    }

    private func changeTrial() {
        if isTrial {
            draft.isActive = true
            draft.startTrial(today: .now, calendar: calendar)
        } else {
            draft.endTrial(today: .now, calendar: calendar)
        }
    }

    private func suggestRenewal() {
        guard subscription == nil else { return }
        draft.suggestRenewal(today: .now, calendar: calendar)
    }

    private func requestReminderPermission() {
        Task {
            needsReminderPermission = await !reminderCenter.requestAuthorization()
            if needsReminderPermission { draft.reminder = nil }
        }
    }

    private func checkReminderPermission() async {
        guard draft.reminder != nil else { return }
        needsReminderPermission = await !reminderCenter.isAuthorized()
    }

    private func save() {
        do {
            let values = try draft.validated(calendar: calendar, locale: locale)
            let store = SubscriptionStore(context: modelContext)
            if let subscription {
                try store.update(
                    subscription,
                    with: values,
                    rewritingHistory: rewritesHistory,
                    calendar: calendar
                )
            } else {
                try store.add(values, calendar: calendar)
            }
            dismiss()
        } catch let error as SubscriptionDraftError {
            errorMessage = error.message
        } catch {
            errorMessage = "저장하지 못했어요"
        }
    }
}
