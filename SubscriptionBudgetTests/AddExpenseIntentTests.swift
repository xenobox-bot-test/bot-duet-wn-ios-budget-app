import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class AddExpenseIntentTests: XCTestCase {
    private var container: ModelContainer!
    private var calendar: Calendar!

    override func setUpWithError() throws {
        container = try AppStore.openInMemory()
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testShortcutSavesAnExpense() throws {
        let date = Date(timeIntervalSince1970: 1_798_182_000)
        let intent = intent(" 커피 ", 4.5, .usd, .food)

        try record(intent, at: date)

        let saved = try XCTUnwrap(expenses().first)
        XCTAssertEqual(saved.title, "커피")
        XCTAssertEqual(try saved.money(), Money(minorUnits: 450, currency: .usd))
        XCTAssertEqual(saved.category, .food)
        XCTAssertEqual(saved.spentAt, date)
        XCTAssertEqual(saved.timeZoneIdentifier, "Asia/Seoul")
    }

    func testLeftOutCategoryFollowsTheLatestExpenseWithThatName() throws {
        try record(intent("점심", 9_000), at: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(try expenses().map(\.category), [.other])

        try record(intent("점심", 9_000, .krw, .food), at: Date(timeIntervalSince1970: 200))
        try record(intent("점심", 9_000, .krw, .health), at: Date(timeIntervalSince1970: 100))
        try record(intent("점심", 1_234), at: Date(timeIntervalSince1970: 300))

        let latest = try XCTUnwrap(expenses().first { $0.amountMinorUnits == 1_234 })
        XCTAssertEqual(latest.category, .food)
    }

    func testBrokenValuesAreNotSaved() throws {
        assertInvalid(intent("  ", 1_000), .emptyTitle)
        for amount in [0, -1, 0.4, 12.5, .infinity, .nan, 1e30, 100_000_000_000_001] {
            assertInvalid(intent("점심", amount), .invalidAmount)
        }
        assertInvalid(intent("점심", 1.005, .usd), .invalidAmount)
        XCTAssertTrue(try expenses().isEmpty)
    }

    func testAmountsKeepTheirCents() {
        for cents in 1...2_000 {
            XCTAssertEqual(Money(spoken: Double(cents) / 100, currency: .usd)?.minorUnits, cents)
        }
        XCTAssertEqual(Money(spoken: 100_000_000_000_000, currency: .krw)?.minorUnits, 100_000_000_000_000)
    }

    func testShortcutNamesMatchTheApp() {
        XCTAssertEqual(SpendingCategory.caseDisplayRepresentations.count, SpendingCategory.allCases.count)
        for category in SpendingCategory.allCases {
            let title = SpendingCategory.caseDisplayRepresentations[category].map { String(localized: $0.title) }
            XCTAssertEqual(title, category.displayName)
        }
        XCTAssertEqual(Set(Currency.caseDisplayRepresentations.keys), Set(Currency.allCases))
    }

    private func intent(
        _ name: String,
        _ amount: Double,
        _ currency: Currency = .krw,
        _ category: SpendingCategory? = nil
    ) -> AddExpenseIntent {
        let intent = AddExpenseIntent()
        intent.name = name
        intent.amount = amount
        intent.currency = currency
        intent.category = category
        return intent
    }

    private func record(_ intent: AddExpenseIntent, at date: Date) throws {
        _ = try intent.record(in: container.mainContext, at: date, calendar: calendar)
    }

    private func assertInvalid(
        _ intent: AddExpenseIntent,
        _ expected: ExpenseDraftError,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(try record(intent, at: .now), line: line) { error in
            XCTAssertEqual(error as? ExpenseDraftError, expected, line: line)
        }
    }

    private func expenses() throws -> [Expense] {
        try container.mainContext.fetch(FetchDescriptor<Expense>())
    }
}
