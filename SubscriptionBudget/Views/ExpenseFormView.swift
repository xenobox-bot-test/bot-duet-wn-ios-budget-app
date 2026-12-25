import SwiftData
import SwiftUI

struct ExpenseFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @State private var draft: ExpenseDraft
    @State private var forecast: BudgetStatus?
    @State private var errorMessage: String?

    private let expense: Expense?

    init(draft: ExpenseDraft, expense: Expense? = nil) {
        _draft = State(initialValue: draft)
        self.expense = expense
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("내용", text: $draft.title)
                TextField("금액", text: $draft.amountText)
                    .keyboardType(draft.currency.fractionDigits == 0 ? .numberPad : .decimalPad)
                Picker("통화", selection: $draft.currency) {
                    ForEach(Currency.allCases, id: \.self) { Text($0.rawValue) }
                }
                Picker("분류", selection: $draft.category) {
                    ForEach(SpendingCategory.allCases, id: \.self) { Text($0.displayName) }
                }
                if let forecast, let message = message(for: forecast) {
                    WarningRow(text: message, isUrgent: forecast.level == .exceeded)
                }
                DatePicker("날짜", selection: $draft.spentAt, displayedComponents: .date)
                TextField("메모", text: $draft.note, axis: .vertical)
                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(Color.warning)
                }
            }
            .onChange(of: draft, initial: true) { updateForecast() }
            .navigationTitle(expense == nil ? "지출 추가" : "지출 편집")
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

    private func updateForecast() {
        guard
            let money = AmountParser.parse(draft.amountText, currency: draft.currency, locale: locale),
            money.minorUnits > 0
        else {
            forecast = nil
            return
        }
        forecast = try? BudgetStore(context: modelContext).forecast(
            saving: money,
            for: draft.category,
            on: draft.spentAt,
            replacing: expense,
            calendar: calendar
        )
    }

    private func message(for forecast: BudgetStatus) -> String? {
        let month = draft.spentAt.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month()
        )
        let budget = "저장하면 \(month) \(draft.category.displayName) 예산"
        let difference = forecast.difference.formatted(locale: locale)
        return switch forecast.level {
        case .within: nil
        case .near: "\(budget)이 \(difference) 남아요"
        case .exceeded: "\(budget)을 \(difference) 넘어요"
        }
    }

    private func save() {
        do {
            let values = try draft.validated(locale: locale)
            let store = ExpenseStore(context: modelContext)
            if let expense {
                try store.update(expense, with: values, calendar: calendar)
            } else {
                try store.add(values, calendar: calendar)
            }
            dismiss()
        } catch let error as ExpenseDraftError {
            errorMessage = error.message
        } catch {
            errorMessage = "저장하지 못했어요"
        }
    }
}
