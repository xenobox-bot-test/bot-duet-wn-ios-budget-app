import SwiftData
import SwiftUI

struct BudgetFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @State private var amountText: String
    @State private var currency: Currency
    @State private var rewritesHistory = false
    @State private var errorMessage: String?
    @State private var averages: [AverageSpending] = []

    private let category: SpendingCategory
    private let hasLimit: Bool
    private let locale: Locale

    init(category: SpendingCategory, limit: Money?, locale: Locale) {
        self.category = category
        self.locale = locale
        hasLimit = limit != nil
        _amountText = State(
            initialValue: limit.map { AmountParser.editableText(for: $0, locale: locale) } ?? ""
        )
        _currency = State(initialValue: limit?.currency ?? .krw)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("월 한도", text: $amountText)
                        .keyboardType(currency.fractionDigits == 0 ? .numberPad : .decimalPad)
                    Picker("통화", selection: $currency) {
                        ForEach(Currency.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    if let average = averages.first(where: { $0.money.currency == currency }) {
                        averageRow(average)
                    }
                }
                HistoryRewriteSection(
                    rewritesHistory: $rewritesHistory,
                    keepingExplanation: "한도를 정하거나 바꾸거나 없애면 이번 달부터 적용하고 지난달까지는 그대로 둬요.",
                    rewritingExplanation: "지난달까지의 예산 초과도 지금 입력한 값으로 다시 계산해요."
                )
                if hasLimit {
                    Button("한도 없애기", role: .destructive) {
                        perform {
                            try $0.removeLimit(
                                for: category,
                                rewritingHistory: rewritesHistory,
                                calendar: calendar
                            )
                        }
                    }
                }
                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(Color.warning)
                }
            }
            .onAppear(perform: loadAverages)
            .navigationTitle("\(category.displayName) 예산")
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

    private func averageRow(_ average: AverageSpending) -> some View {
        Button {
            amountText = AmountParser.editableText(for: average.money, locale: locale)
        } label: {
            AdaptiveRow {
                Text(average.monthCount == 1 ? "지난달에 쓴 돈" : "최근 \(average.monthCount)개월 평균")
            } trailing: {
                Text(average.money.formatted(locale: locale))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("한도 칸에 이 금액을 넣어요")
    }

    private func loadAverages() {
        let store = BudgetStore(context: modelContext)
        averages = (try? store.averageSpending(for: category, calendar: calendar)) ?? []
    }

    private func save() {
        guard
            let limit = AmountParser.parse(amountText, currency: currency, locale: locale),
            limit.minorUnits > 0
        else {
            errorMessage = "금액을 확인해 주세요"
            return
        }
        perform {
            try $0.setLimit(
                limit,
                for: category,
                rewritingHistory: rewritesHistory,
                calendar: calendar
            )
        }
    }

    private func perform(_ change: (BudgetStore) throws -> Void) {
        do {
            try change(BudgetStore(context: modelContext))
            dismiss()
        } catch {
            errorMessage = "저장하지 못했어요"
        }
    }
}
