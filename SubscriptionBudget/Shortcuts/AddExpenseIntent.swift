import AppIntents
import Foundation
import SwiftData

struct AddExpenseIntent: AppIntent {
    static let title: LocalizedStringResource = "지출 기록"
    static let description: IntentDescription? = IntentDescription("앱을 열지 않고 지출을 기록해요.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "내용")
    var name: String

    @Parameter(title: "금액")
    var amount: Double

    @Parameter(title: "통화", default: .krw)
    var currency: Currency

    @Parameter(title: "분류")
    var category: SpendingCategory?

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$name)에 쓴 \(\.$amount) 기록") {
            \.$currency
            \.$category
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = try AppStore.shared.get().mainContext
        let values = try record(in: context)
        try? WidgetSnapshot.publish(from: context)
        return .result(dialog: "\(answer(after: values, in: context))")
    }

    @MainActor
    func answer(
        after values: ValidExpense,
        in context: ModelContext,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        let budgets = (try? budgets(for: values, in: context, calendar: calendar)) ?? []
        let recorded = "\(values.title) \(values.money.formatted(locale: locale)) 기록했어요."
        return ([recorded] + budgets.map { $0.status.sentence(for: $0.scope, locale: locale) })
            .joined(separator: " ")
    }

    @MainActor
    private func budgets(
        for values: ValidExpense, in context: ModelContext, calendar: Calendar
    ) throws -> [(scope: BudgetScope, status: BudgetStatus)] {
        let summary = try MonthlySummary(
            expenses: context.fetch(FetchDescriptor<Expense>()),
            subscriptions: context.fetch(FetchDescriptor<RecurringSubscription>()),
            budgets: context.fetch(FetchDescriptor<CategoryBudget>()),
            monthOf: values.spentAt,
            calendar: calendar
        )
        let scopes: [BudgetScope] = [.category(values.category), .total]
        return scopes.compactMap { scope in
            guard
                let status = summary.budget(for: scope),
                status.limit.currency == values.money.currency
            else { return nil }
            return (scope, status)
        }
    }

    @MainActor
    func record(
        in context: ModelContext,
        at date: Date = .now,
        calendar: Calendar = .current
    ) throws -> ValidExpense {
        let store = ExpenseStore(context: context)
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw ExpenseDraftError.emptyTitle }
        guard let money = Money(spoken: amount, currency: currency) else {
            throw ExpenseDraftError.invalidAmount
        }
        let values = ValidExpense(
            title: title,
            money: money,
            spentAt: date,
            category: try category ?? store.usualCategory(for: title) ?? .other,
            note: ""
        )
        try store.add(values, calendar: calendar)
        return values
    }
}

extension Money {
    init?(spoken amount: Double, currency: Currency) {
        guard
            amount.isFinite,
            amount > 0,
            amount <= Double(AmountParser.largestMinorUnits),
            let money = try? Money(amount: Decimal(amount), currency: currency),
            (1...AmountParser.largestMinorUnits).contains(money.minorUnits),
            abs(NSDecimalNumber(decimal: money.amount).doubleValue - amount) < 0.000_1
        else { return nil }
        self = money
    }
}

struct BudgetShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddExpenseIntent(),
            phrases: ["\(.applicationName)에 지출 기록", "\(.applicationName) 지출 추가"],
            shortTitle: "지출 기록",
            systemImageName: "plus.circle"
        )
        AppShortcut(
            intent: CheckSpendingIntent(),
            phrases: ["\(.applicationName)에서 쓴 돈 확인", "\(.applicationName) 이번 달 얼마 썼어"],
            shortTitle: "쓴 돈 확인",
            systemImageName: "wonsign.circle"
        )
        AppShortcut(
            intent: CheckPaymentsIntent(),
            phrases: ["\(.applicationName)에서 낼 구독료 확인", "\(.applicationName) 곧 낼 돈 알려 줘"],
            shortTitle: "낼 구독료 확인",
            systemImageName: "calendar.badge.clock"
        )
    }
}
