import XCTest
@testable import SubscriptionBudget

final class CategoryChangeTests: XCTestCase {
    private let locale = Locale(identifier: "ko_KR")
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testCategoriesAreComparedThroughTheSameDay() throws {
        let paces: [SpendingCategory: MonthPace] = [
            .food: try pace([spent(9_000, 12, 3), spent(20_000, 11, 4), spent(50_000, 11, 20)]),
            .transport: try pace([spent(5_000, 12, 5)]),
            .health: try pace([spent(700, 12, 1), spent(700, 11, 2)])
        ]
        let changes = CategoryChange.all(in: paces, currency: .krw, through: 5)
        XCTAssertEqual(changes.map(\.category), [.transport, .food])
        XCTAssertEqual(changes.map { $0.sentence(locale: locale) }, ["₩5,000 더 썼어요", "₩11,000 덜 썼어요"])
        XCTAssertEqual(
            CategoryChange.all(in: paces, currency: .krw, through: 3).map(\.category), [.food]
        )
        XCTAssertEqual(CategoryChange.all(in: paces, currency: .usd, through: 5), [])
    }

    func testSubscriptionsCountOnlyInTheirCategory() throws {
        let start = try date(2026, 12, 4)
        let music = try RecurringSubscription(
            name: "Music",
            money: Money(minorUnits: 10_900, currency: .krw),
            billingCycle: .monthly,
            startedAt: start,
            nextRenewalAt: start,
            category: .entertainment,
            timeZone: calendar.timeZone
        ).planned(in: calendar)
        let paces: [SpendingCategory: MonthPace] = [
            .entertainment: try pace([], [music], .entertainment),
            .food: try pace([], [music], .food)
        ]
        XCTAssertEqual(
            CategoryChange.all(in: paces, currency: .krw, through: 5),
            [CategoryChange(category: .entertainment, difference: Money(minorUnits: 10_900, currency: .krw))]
        )
    }

    private func pace(
        _ expenses: [DatedAmount],
        _ subscriptions: [PlannedSubscription] = [],
        _ category: SpendingCategory? = nil
    ) throws -> MonthPace {
        let today = try date(2026, 12, 5)
        return try XCTUnwrap(MonthPace(
            expenses: expenses,
            subscriptions: subscriptions,
            category: category,
            monthOf: today,
            today: today,
            calendar: calendar
        ))
    }

    private func spent(_ amount: Int, _ month: Int, _ day: Int) throws -> DatedAmount {
        DatedAmount(money: Money(minorUnits: amount, currency: .krw), date: try date(2026, month, day))
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
