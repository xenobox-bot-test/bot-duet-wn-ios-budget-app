import SwiftUI
import XCTest
@testable import SubscriptionBudget

@MainActor
final class LargeTextLayoutTests: XCTestCase {
    private let width = 330.0
    private let money = Money(minorUnits: 1_234_000, currency: .krw)

    func testSubscriptionRowKeepsShortTextOnOneLine() {
        let subscription = RecurringSubscription(
            name: "Music",
            money: money,
            billingCycle: .monthly,
            startedAt: .now,
            nextRenewalAt: .now
        )
        let height = height(of: SubscriptionRow(subscription: subscription, renewalDate: .now))
        XCTAssertLessThan(height, lines(body: 2, caption: 3) + 24)
    }

    func testExpenseRowKeepsShortTextOnOneLine() {
        let expense = Expense(title: "Lunch", money: money, spentAt: .now, category: .food)
        XCTAssertLessThan(height(of: ExpenseRow(expense: expense)), lines(body: 2, caption: 2) + 24)
    }

    func testCategoryRowKeepsShortTextOnOneLine() throws {
        let summary = try XCTUnwrap(
            MonthlySummary(
                expenses: [SpendingItem(category: .food, money: money)],
                subscriptions: [],
                limits: [BudgetLimit(category: .food, limit: Money(minorUnits: 100_000, currency: .krw))]
            ).categories.first
        )
        XCTAssertLessThan(height(of: CategorySummaryRow(summary: summary)), lines(body: 2, caption: 4) + 48)
    }

    func testCalendarKeepsEachDayOnOneLine() {
        let plan = MonthlyPlan(subscriptions: [], monthOf: .now, calendar: .current)
        let calendar = MonthCalendarView(plan: plan, selectedDay: .constant(nil))
        let weeks = (MonthGrid.cells(monthOf: .now, calendar: .current).count + 6) / 7
        XCTAssertLessThan(
            height(of: calendar), lines(body: weeks, caption: 1) + Double(weeks + 1) * 20
        )
    }

    private func height(of view: some View) -> Double {
        let content = view
            .environment(\.locale, Locale(identifier: "ko_KR"))
            .dynamicTypeSize(.accessibility5)
        let size = UIHostingController(rootView: content)
            .sizeThatFits(in: CGSize(width: width, height: 10_000))
        print("HEIGHT \(type(of: view)): \(size.height)")
        return size.height
    }

    private func lines(body: Int, caption: Int) -> Double {
        let largest = UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
        let height = { UIFont.preferredFont(forTextStyle: $0, compatibleWith: largest).lineHeight }
        return Double(body) * height(.body) + Double(caption) * height(.caption1)
    }
}
