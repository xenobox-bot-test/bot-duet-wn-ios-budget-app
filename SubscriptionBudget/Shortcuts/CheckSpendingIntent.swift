import AppIntents
import Foundation
import SwiftData

struct CheckSpendingIntent: AppIntent {
    static let title: LocalizedStringResource = "쓴 돈 확인"
    static let description: IntentDescription? = IntentDescription("앱을 열지 않고 오늘과 이번 달에 쓴 돈을 알려 줘요.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let answer = try self.answer(from: AppStore.shared.get().mainContext)
        return .result(dialog: "\(answer)")
    }

    @MainActor
    func answer(
        from context: ModelContext,
        at date: Date = .now,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) throws -> String {
        let expenses = try context.fetch(FetchDescriptor<Expense>())
        let summary = try MonthlySummary(
            expenses: expenses,
            subscriptions: try context.fetch(FetchDescriptor<RecurringSubscription>()),
            budgets: try context.fetch(FetchDescriptor<CategoryBudget>()),
            monthOf: date,
            calendar: calendar
        )
        var sentences: [String] = []
        if let today = try DaySpending(expenses: expenses, on: date, calendar: calendar) {
            sentences.append("오늘 \(today.totals.formattedList(locale: locale)) 썼어요.")
        } else {
            sentences.append("오늘은 아직 쓴 돈이 없어요.")
        }
        if !summary.totals.isEmpty {
            sentences.append("이번 달은 구독까지 \(summary.totals.formattedList(locale: locale)) 들어요.")
        }
        if let budget = summary.totalBudget {
            let difference = budget.difference.formatted(locale: locale)
            sentences.append(
                budget.level == .exceeded ? "전체 예산을 \(difference) 넘었어요." : "전체 예산은 \(difference) 남았어요."
            )
        }
        return sentences.joined(separator: " ")
    }
}
