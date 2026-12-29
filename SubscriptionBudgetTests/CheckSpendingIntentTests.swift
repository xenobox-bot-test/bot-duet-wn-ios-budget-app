import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class CheckSpendingIntentTests: XCTestCase {
    private var container: ModelContainer!
    private var calendar: Calendar!
    private let locale = Locale(identifier: "ko_KR")

    override func setUpWithError() throws {
        container = try AppStore.openInMemory()
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testAnswerCoversTodayTheMonthAndTheBudget() throws {
        try add(won(300_000), on: 3)
        try add(won(12_000), on: 25)
        let subscription = RecurringSubscription(
            name: "Music",
            money: won(10_000),
            billingCycle: .monthly,
            startedAt: try day(28),
            nextRenewalAt: try day(28),
            timeZone: calendar.timeZone
        )
        container.mainContext.insert(subscription)
        XCTAssertEqual(try answer(on: 25), "오늘 ₩12,000 썼어요. 이번 달은 구독까지 ₩322,000 들어요.")

        let budgets = BudgetStore(context: container.mainContext)
        try budgets.setLimit(won(400_000), for: BudgetScope.total, at: day(1), calendar: calendar)
        XCTAssertEqual(
            try answer(on: 25),
            "오늘 ₩12,000 썼어요. 이번 달은 구독까지 ₩322,000 들어요. 전체 예산은 ₩78,000 남았어요."
        )
        try budgets.setLimit(won(300_000), for: BudgetScope.total, at: day(1), calendar: calendar)
        XCTAssertEqual(
            try answer(on: 26),
            "오늘은 아직 쓴 돈이 없어요. 이번 달은 구독까지 ₩322,000 들어요. 전체 예산을 ₩22,000 넘었어요."
        )
    }

    func testAnswerWithoutRecordsOrWithSeveralCurrencies() throws {
        XCTAssertEqual(try answer(on: 25), "오늘은 아직 쓴 돈이 없어요.")
        try add(won(12_000), on: 25)
        try add(Money(minorUnits: 450, currency: .usd), on: 25)
        XCTAssertEqual(
            try answer(on: 25), "오늘 ₩12,000 + US$4.50 썼어요. 이번 달은 구독까지 ₩12,000 + US$4.50 들어요."
        )
    }

    private func answer(on number: Int) throws -> String {
        try CheckSpendingIntent().answer(
            from: container.mainContext, at: day(number), calendar: calendar, locale: locale
        )
    }

    private func add(_ money: Money, on number: Int) throws {
        try ExpenseStore(context: container.mainContext).add(
            ValidExpense(title: "점심", money: money, spentAt: day(number), category: .food, note: ""),
            calendar: calendar
        )
    }

    private func day(_ number: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: number, hour: 12)))
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }
}
