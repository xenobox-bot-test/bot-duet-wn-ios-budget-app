import SwiftData
import SwiftUI

struct SubscriptionFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @State private var draft: SubscriptionDraft
    @State private var rewritesHistory = false
    @State private var errorMessage: String?

    private let subscription: RecurringSubscription?

    init(draft: SubscriptionDraft, subscription: RecurringSubscription? = nil) {
        _draft = State(initialValue: draft)
        self.subscription = subscription
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("구독") {
                    TextField("이름", text: $draft.name)
                    TextField("금액", text: $draft.amountText)
                        .keyboardType(draft.currency.fractionDigits == 0 ? .numberPad : .decimalPad)
                    Picker("통화", selection: $draft.currency) {
                        ForEach(Currency.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    Picker("분류", selection: $draft.category) {
                        ForEach(SpendingCategory.allCases, id: \.self) { Text($0.displayName) }
                    }
                }
                Section("결제") {
                    Picker("주기", selection: $draft.billingCycle) {
                        ForEach(BillingCycle.allCases, id: \.self) { Text($0.displayName) }
                    }
                    DatePicker("시작일", selection: $draft.startedAt, displayedComponents: .date)
                    DatePicker("다음 결제일", selection: $draft.nextRenewalAt, displayedComponents: .date)
                    Toggle("사용 중", isOn: $draft.isActive)
                }
                if subscription != nil {
                    Section {
                        Toggle("지난 기록도 바꾸기", isOn: $rewritesHistory)
                    } footer: {
                        Text(
                            rewritesHistory
                                ? "지난달까지의 모든 결제도 지금 입력한 값으로 다시 계산해요."
                                : "금액, 통화, 분류, 주기, 결제일을 바꾸면 이번 달부터 적용하고 지난달까지는 그대로 둬요."
                        )
                    }
                }
                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(Color.warning)
                }
            }
            .onChange(of: draft.startedAt, suggestRenewal)
            .onChange(of: draft.billingCycle, suggestRenewal)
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
    }

    private func suggestRenewal() {
        guard subscription == nil else { return }
        draft.suggestRenewal(today: .now, calendar: calendar)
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
