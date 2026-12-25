import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class PastLimitTests: XCTestCase {
    private var calendar: Calendar!
    private var container: ModelContainer!
    private var store: BudgetStore { BudgetStore(context: container.mainContext) }

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        container = try AppStore.openInMemory()
    }

    func testRaisingLimitKeepsPastWarning() throws {
        try insertExisting(won(10_000))
        XCTAssertEqual(try exceeded(2026, 11, spending: won(15_000)), [.food])

        try set(won(20_000), 2026, 12, 25)

        XCTAssertEqual(try exceeded(2026, 11, spending: won(15_000)), [.food])
        XCTAssertEqual(try exceeded(2026, 12, spending: won(15_000)), [])
        XCTAssertEqual(try exceeded(2027, 1, spending: won(15_000)), [])
    }

    func testLoweringLimitAddsNoPastWarning() throws {
        try insertExisting(won(20_000))
        try set(won(10_000), 2026, 12, 25)

        XCTAssertEqual(try exceeded(2026, 11, spending: won(15_000)), [])
        XCTAssertEqual(try exceeded(2026, 12, spending: won(15_000)), [.food])
    }

    func testEachLimitKeepsItsOwnMonths() throws {
        try insertExisting(won(1_000))
        try set(won(2_000), 2026, 10, 1)
        try set(won(3_000), 2026, 12, 1)
        try set(won(4_000), 2026, 12, 31)

        XCTAssertEqual(
            try (9...12).map { try limit(2026, $0) },
            [won(1_000), won(2_000), won(2_000), won(4_000)]
        )
        XCTAssertEqual(try budget()?.pastLimits.count, 2)
    }

    func testRewritingHistoryReplacesEveryMonth() throws {
        try insertExisting(won(1_000))
        try set(won(2_000), 2026, 11, 1)
        try set(won(3_000), 2026, 12, 25, rewritingHistory: true)

        XCTAssertEqual(
            try (9...12).map { try limit(2026, $0) },
            Array(repeating: won(3_000), count: 4)
        )
        XCTAssertEqual(try budget()?.pastLimits, [])
    }

    func testCurrencyChangeKeepsPastCurrency() throws {
        let dollars = Money(minorUnits: 2_000, currency: .usd)
        try insertExisting(won(10_000))
        try set(dollars, 2026, 12, 25)

        XCTAssertEqual(try limit(2026, 11), won(10_000))
        XCTAssertEqual(try limit(2026, 12), dollars)
        XCTAssertEqual(try exceeded(2026, 11, spending: won(15_000)), [.food])
        XCTAssertEqual(try exceeded(2026, 12, spending: won(15_000)), [])
        XCTAssertEqual(
            try exceeded(2026, 12, spending: Money(minorUnits: 2_001, currency: .usd)),
            [.food]
        )
    }

    func testRemovingLimitKeepsPastWarning() throws {
        try insertExisting(won(10_000))
        try remove(2026, 12, 25)

        XCTAssertNil(try budget()?.limit())
        XCTAssertEqual(try exceeded(2026, 11, spending: won(15_000)), [.food])
        XCTAssertEqual(try exceeded(2026, 12, spending: won(15_000)), [])
    }

    func testRemovingLimitWithHistoryDeletesTheBudget() throws {
        try insertExisting(won(10_000))
        try set(won(20_000), 2026, 11, 1)
        try remove(2026, 12, 25, rewritingHistory: true)

        XCTAssertNil(try budget())
        XCTAssertEqual(try exceeded(2026, 10, spending: won(15_000)), [])
    }

    func testMonthsBetweenRemovalAndNewLimitStayWithoutLimit() throws {
        try insertExisting(won(1_000))
        try remove(2026, 10, 5)
        try set(won(2_000), 2026, 12, 25)

        XCTAssertEqual(
            try (9...12).map { try limit(2026, $0) },
            [won(1_000), nil, nil, won(2_000)]
        )
    }

    func testFirstLimitStartsThisMonthUnlessHistoryIsRewritten() throws {
        try set(won(1_000), 2026, 12, 25)
        XCTAssertNil(try limit(2026, 11))
        XCTAssertEqual(try limit(2026, 12), won(1_000))

        try set(won(1_000), 2026, 12, 25, rewritingHistory: true)
        XCTAssertEqual(try limit(2026, 11), won(1_000))
    }

    func testLimitAddedAndRemovedInOneMonthLeavesNothing() throws {
        try set(won(1_000), 2026, 12, 1)
        try remove(2026, 12, 25)
        XCTAssertNil(try budget())
    }

    func testSameOrRestoredLimitKeepsNoHistory() throws {
        try insertExisting(won(1_000))
        try set(won(1_000), 2026, 12, 1)
        XCTAssertEqual(try budget()?.pastLimits, [])

        try set(won(2_000), 2026, 12, 2)
        try set(won(1_000), 2026, 12, 3)
        XCTAssertEqual(try budget()?.pastLimits, [])
        XCTAssertEqual(try limit(2026, 11), won(1_000))
    }

    func testPastLimitsSurviveReopeningTheStore() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        try autoreleasepool {
            container = try AppStore.open(at: url)
            try insertExisting(won(1_000))
            try set(won(2_000), 2026, 11, 1)
            try remove(2026, 12, 25)
        }
        container = try AppStore.open(at: url)
        XCTAssertEqual(
            try (10...12).map { try limit(2026, $0) },
            [won(1_000), won(2_000), nil]
        )
    }

    private func insertExisting(_ limit: Money) throws {
        container.mainContext.insert(CategoryBudget(category: .food, limit: limit))
        try container.mainContext.save()
    }

    private func set(
        _ limit: Money,
        _ year: Int,
        _ month: Int,
        _ day: Int,
        rewritingHistory: Bool = false
    ) throws {
        try store.setLimit(
            limit,
            for: .food,
            rewritingHistory: rewritingHistory,
            at: date(year, month, day),
            calendar: calendar
        )
    }

    private func remove(_ year: Int, _ month: Int, _ day: Int, rewritingHistory: Bool = false) throws {
        try store.removeLimit(
            for: .food,
            rewritingHistory: rewritingHistory,
            at: date(year, month, day),
            calendar: calendar
        )
    }

    private func budget() throws -> CategoryBudget? {
        try container.mainContext.fetch(FetchDescriptor<CategoryBudget>()).first
    }

    private func limit(_ year: Int, _ month: Int) throws -> Money? {
        try budget()?.limit(inMonthOf: date(year, month, 1), calendar: calendar)?.limit
    }

    private func exceeded(_ year: Int, _ month: Int, spending: Money) throws -> [SpendingCategory] {
        try MonthlySummary(
            expenses: [SpendingItem(category: .food, money: spending)],
            subscriptions: [],
            limits: [budget()?.limit(inMonthOf: date(year, month, 1), calendar: calendar)]
                .compactMap { $0 }
        ).categories(at: .exceeded).map(\.category)
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
