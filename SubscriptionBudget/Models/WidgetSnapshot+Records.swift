import Foundation
import SwiftData
import WidgetKit

extension WidgetSnapshot {
    private static let paymentCount = 10

    init(
        expenses: [Expense],
        subscriptions: [RecurringSubscription],
        budgets: [CategoryBudget],
        isHidden: Bool,
        at date: Date,
        calendar: Calendar,
        locale: Locale
    ) throws {
        guard !isHidden, let month = calendar.dateInterval(of: .month, for: date) else {
            self.init(content: nil)
            return
        }
        let summary = try MonthlySummary(
            expenses: expenses,
            subscriptions: subscriptions,
            budgets: budgets,
            monthOf: date,
            calendar: calendar
        )
        let planned = try subscriptions.filter(\.hasPayments).map { try $0.planned(in: calendar) }
        let today = calendar.startOfDay(for: date)
        let payments = [date, month.end]
            .flatMap { MonthlyPlan(subscriptions: planned, monthOf: $0, calendar: calendar).payments }
            .filter { $0.date >= today }
            .prefix(Self.paymentCount)
            .map { Payment(name: $0.name, amount: $0.money.formatted(locale: locale), date: $0.date) }
        let totals = summary.totals.isEmpty ? [Money.zero(.krw)] : summary.totals
        self.init(
            content: Content(
                month: month,
                total: totals.formattedList(locale: locale),
                budget: summary.totalBudget.map {
                    let difference = $0.difference.formatted(locale: locale)
                    return $0.level == .exceeded ? "예산 \(difference) 넘음" : "예산 \(difference) 남음"
                },
                payments: Array(payments)
            )
        )
    }

    func publish(in defaults: UserDefaults? = WidgetSnapshot.shared) {
        guard self != WidgetSnapshot(savedIn: defaults) else { return }
        save(in: defaults)
        WidgetCenter.shared.reloadTimelines(ofKind: Self.kind)
    }

    @MainActor
    static func publish(from context: ModelContext, calendar: Calendar = .current, locale: Locale = .current) throws {
        try WidgetSnapshot(
            expenses: context.fetch(FetchDescriptor<Expense>()),
            subscriptions: context.fetch(FetchDescriptor<RecurringSubscription>()),
            budgets: context.fetch(FetchDescriptor<CategoryBudget>()),
            isHidden: UserDefaults.app.bool(forKey: AppLock.key),
            at: .now,
            calendar: calendar,
            locale: locale
        )
        .publish()
    }
}
