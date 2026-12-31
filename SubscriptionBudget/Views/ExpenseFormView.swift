import SwiftData
import SwiftUI

struct ExpenseFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @AppStorage(SpendingCurrencyPicker.key) private var usualCurrency = Currency.krw
    @State private var draft: ExpenseDraft
    @State private var savedDraft: ExpenseDraft
    @State private var frequentExpenses: [FrequentExpense] = []
    @State private var suggestedTitles: [String] = []
    @State private var recentTags: [String] = []
    @State private var lastExpense: ValidExpense?
    @State private var forecasts: [BudgetScope: BudgetStatus] = [:]
    @State private var isAlreadyRecorded = false
    @State private var hasChosenCategory: Bool
    @State private var savedTitle: String?
    @State private var savedCount = 0
    @State private var isLoadingReceipt = false
    @State private var errorMessage: String?

    private static let recentDays = ["오늘", "어제", "그저께"]

    private let expense: Expense?

    init(draft: ExpenseDraft, expense: Expense? = nil) {
        _draft = State(initialValue: draft)
        _savedDraft = State(initialValue: draft)
        _hasChosenCategory = State(initialValue: !draft.isUntouched || draft.category != .other)
        self.expense = expense
    }

    var body: some View {
        NavigationStack {
            Form {
                if !frequentExpenses.isEmpty {
                    Section {
                        ForEach(frequentExpenses, content: frequentRow)
                    } header: {
                        Text("자주 쓰는 지출")
                            .foregroundStyle(Color.supporting)
                    }
                }
                TextField("내용", text: $draft.title)
                ForEach(suggestedTitles, id: \.self) { title in
                    Button {
                        draft.title = title
                    } label: {
                        Label(title, systemImage: "clock.arrow.circlepath")
                    }
                    .accessibilityHint("전에 적은 내용으로 채워요")
                }
                TextField("금액", text: $draft.amountText)
                    .keyboardType(draft.currency.fractionDigits == 0 ? .numberPad : .decimalPad)
                if let lastExpense, draft.amountText.isEmpty {
                    Button {
                        draft.fillAmount(from: lastExpense, locale: locale)
                    } label: {
                        Label(text(for: lastExpense), systemImage: "arrow.uturn.backward.circle")
                    }
                    .accessibilityHint("지난번에 쓴 금액으로 채워요")
                }
                AmountStepsRow(text: $draft.amountText, currency: draft.currency)
                ForEach(scopes, id: \.self) { scope in
                    if let forecast = forecasts[scope], let message = message(for: forecast, scope) {
                        WarningRow(text: message, isUrgent: forecast.level == .exceeded)
                    }
                }
                if isAlreadyRecorded {
                    WarningRow(
                        text: "같은 날 같은 지출을 이미 기록했어요. 또 쓴 것이면 그대로 저장하세요",
                        isUrgent: false,
                        systemImage: "doc.on.doc"
                    )
                }
                Picker("통화", selection: $draft.currency) {
                    ForEach(Currency.allCases, id: \.self) { Text($0.rawValue) }
                }
                WonAmountRow(amount: amount) { draft.fillAmount($0, locale: locale) }
                if expense != nil {
                    RefundRow(draft: $draft)
                }
                Picker("분류", selection: chosenCategory) {
                    ForEach(SpendingCategory.allCases, id: \.self) { Text($0.displayName) }
                }
                if expense == nil {
                    Picker("지출한 날", selection: daysAgo) {
                        ForEach(0..<Self.recentDays.count, id: \.self) {
                            Text(Self.recentDays[$0]).tag(Int?.some($0))
                        }
                    }
                    .pickerStyle(.segmented)
                }
                DatePicker("날짜", selection: $draft.spentAt, displayedComponents: .date)
                if expense == nil {
                    InstalmentRows(count: $draft.instalments, amount: amount)
                }
                TextField("메모", text: $draft.note, axis: .vertical)
                NoteLinkRows(note: draft.note)
                TagRows(note: $draft.note, recent: recentTags)
                SplitAmountRows(text: $draft.amountText, title: draft.title, currency: draft.currency)
                    .id(savedCount)
                ReceiptSection(
                    photo: $draft.receipt,
                    isLoading: $isLoadingReceipt,
                    makeFile: {
                        ReceiptFile(title: draft.title, spentAt: draft.spentAt, photo: $0, calendar: calendar)
                    },
                    amount: amount
                ) {
                    draft.fillAmount($0, locale: locale)
                }
                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(Color.warning)
                }
                if expense == nil {
                    Section {
                        if let savedTitle {
                            Label("'\(savedTitle)' 지출을 저장했어요", systemImage: "checkmark.circle")
                                .foregroundStyle(Color.supporting)
                        }
                        Button("저장하고 하나 더 적기", action: saveAndContinue)
                            .disabled(isLoadingReceipt)
                    }
                }
            }
            .onAppear {
                useUsualCurrency()
                loadFrequentExpenses()
                loadRecentTags()
            }
            .onChange(of: draft.title) {
                useUsualCategory()
                suggestTitles()
                findLastExpense()
            }
            .onChange(of: draft, initial: true) {
                updateForecast()
                isAlreadyRecorded = findsSameExpense()
            }
            .navigationTitle(expense == nil ? "지출 추가" : "지출 편집")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        if save() { dismiss() }
                    }
                    .disabled(isLoadingReceipt)
                }
            }
        }
        .interactiveDismissDisabled(draft != savedDraft)
    }

    private func frequentRow(_ frequent: FrequentExpense) -> some View {
        Button {
            draft.fill(from: frequent, locale: locale)
            hasChosenCategory = true
            frequentExpenses = []
        } label: {
            AdaptiveRow {
                VStack(alignment: .leading) {
                    Text(frequent.latest.title)
                    Text(frequent.latest.category.displayName)
                        .font(.caption)
                        .foregroundStyle(Color.supporting)
                }
            } trailing: {
                Text(frequent.latest.money.formatted(locale: locale))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("입력 칸을 채워요. 저장하기 전에 고칠 수 있어요")
    }

    private var chosenCategory: Binding<SpendingCategory> {
        Binding {
            draft.category
        } set: {
            draft.category = $0
            hasChosenCategory = true
        }
    }

    private var daysAgo: Binding<Int?> {
        Binding {
            let days = draft.daysAgo(from: .now, calendar: calendar)
            return Self.recentDays.indices.contains(days) ? days : nil
        } set: {
            if let days = $0 {
                draft.move(toDaysAgo: days, from: .now, calendar: calendar)
            }
        }
    }

    private func useUsualCurrency() {
        guard expense == nil, draft.isUntouched, draft == savedDraft, draft.currency == .krw else { return }
        draft.currency = usualCurrency
        savedDraft = draft
    }

    private func useUsualCategory() {
        guard expense == nil, !hasChosenCategory else { return }
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            !title.isEmpty,
            let category = try? ExpenseStore(context: modelContext).usualCategory(for: title)
        else { return }
        draft.category = category
    }

    private func suggestTitles() {
        guard expense == nil else { return }
        suggestedTitles = (try? ExpenseStore(context: modelContext).titles(like: draft.title)) ?? []
    }

    private func findLastExpense() {
        guard expense == nil else { return }
        lastExpense = try? ExpenseStore(context: modelContext).lastExpense(titled: draft.title, calendar: calendar)
    }

    private func text(for last: ValidExpense) -> String {
        let day = last.spentAt.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month().day()
        )
        return "지난번 \(last.money.formatted(locale: locale)), \(day)"
    }

    private func loadFrequentExpenses() {
        guard expense == nil, draft.isUntouched else { return }
        frequentExpenses = (try? ExpenseStore(context: modelContext).frequentExpenses(calendar: calendar)) ?? []
    }

    private var amount: Money? {
        AmountParser.parse(draft.amountText, currency: draft.currency, locale: locale)
    }

    private func updateForecast() {
        guard let money = amount?.split(into: draft.instalments).first, money.minorUnits > 0 else {
            forecasts = [:]
            return
        }
        let store = BudgetStore(context: modelContext)
        forecasts = scopes.reduce(into: [:]) { forecasts, scope in
            forecasts[scope] = try? store.forecast(
                saving: money,
                for: scope,
                on: draft.spentAt,
                replacing: expense,
                calendar: calendar
            )
        }
    }

    private func findsSameExpense() -> Bool {
        guard expense == nil, let values = firstInstalment else { return false }
        let store = ExpenseStore(context: modelContext)
        return (try? store.isRecorded(values, calendar: calendar)) ?? false
    }

    private var firstInstalment: ValidExpense? {
        try? draft.validatedInstalments(calendar: calendar, locale: locale).first
    }

    private var scopes: [BudgetScope] {
        [.category(draft.category), .total]
    }

    private func message(for forecast: BudgetStatus, _ scope: BudgetScope) -> String? {
        let month = draft.spentAt.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month()
        )
        let budget = "저장하면 \(month) \(scope.displayName) 예산"
        let difference = forecast.difference.formatted(locale: locale)
        return switch forecast.level {
        case .within: nil
        case .near: "\(budget)이 \(difference) 남아요"
        case .exceeded: "\(budget)을 \(difference) 넘어요"
        }
    }

    private func saveAndContinue() {
        savedTitle = nil
        guard save() else { return }
        savedTitle = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        savedCount += 1
        draft = draft.next
        savedDraft = draft
        hasChosenCategory = false
        loadFrequentExpenses()
        loadRecentTags()
    }

    private func loadRecentTags() {
        recentTags = (try? RecentTags(context: modelContext).fromExpenses()) ?? []
    }

    private func save() -> Bool {
        do {
            let store = ExpenseStore(context: modelContext)
            if let expense {
                try store.update(expense, with: draft.validated(locale: locale), calendar: calendar)
            } else {
                try store.add(
                    draft.validatedInstalments(calendar: calendar, locale: locale),
                    calendar: calendar
                )
            }
            errorMessage = nil
            return true
        } catch let error as ExpenseDraftError {
            errorMessage = error.message
        } catch {
            errorMessage = "저장하지 못했어요"
        }
        return false
    }
}
