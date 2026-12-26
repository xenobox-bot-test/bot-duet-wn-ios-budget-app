import XCTest
@testable import SubscriptionBudget

@MainActor
final class RecordFilterTests: XCTestCase {
    func testDefaultFilterMatchesEverything() {
        XCTAssertTrue(RecordFilter().matches(expense: expense("점심")))
        XCTAssertTrue(RecordFilter().matches(subscription: subscription("Music", isActive: false)))
    }

    func testBlankQueryMatchesEverything() {
        XCTAssertTrue(RecordFilter(query: "  \n").matches(expense: expense("점심")))
    }

    func testOnlyARealConditionNarrows() {
        XCTAssertFalse(RecordFilter().isNarrowing)
        XCTAssertFalse(RecordFilter(query: " \n").isNarrowing)
        XCTAssertTrue(RecordFilter(query: "점심").isNarrowing)
        XCTAssertTrue(RecordFilter(category: .food).isNarrowing)
        XCTAssertTrue(RecordFilter(activity: .paused).isNarrowing)
    }

    func testQueryIgnoresCaseAndSearchesTitleAndNote() {
        let record = expense("Coffee Beans", note: "회사 간식")
        XCTAssertTrue(RecordFilter(query: "coffee").matches(expense: record))
        XCTAssertTrue(RecordFilter(query: "간식").matches(expense: record))
        XCTAssertFalse(RecordFilter(query: "tea").matches(expense: record))
    }

    func testQueryIgnoresCharacterWidth() {
        XCTAssertTrue(RecordFilter(query: "ｍｕｓｉｃ").matches(expense: expense("Music")))
        XCTAssertTrue(RecordFilter(query: "music").matches(expense: expense("ＭＵＳＩＣ")))
        XCTAssertTrue(RecordFilter(query: "점심").matches(expense: expense("점심 １２")))
        XCTAssertFalse(RecordFilter(query: "ｔｅａ").matches(expense: expense("Music")))
    }

    func testEveryTermMustMatch() {
        let record = expense("Coffee Beans", note: "회사 간식")
        XCTAssertTrue(RecordFilter(query: "beans 회사").matches(expense: record))
        XCTAssertFalse(RecordFilter(query: "beans 집").matches(expense: record))
    }

    func testCategoryAndQueryCombine() {
        let record = expense("점심", category: .food)
        XCTAssertTrue(RecordFilter(query: "점", category: .food).matches(expense: record))
        XCTAssertFalse(RecordFilter(query: "점", category: .health).matches(expense: record))
        XCTAssertFalse(RecordFilter(query: "저녁", category: .food).matches(expense: record))
    }

    func testActivityFilterAppliesToSubscriptions() {
        let active = subscription("Music", isActive: true)
        let paused = subscription("Cloud", isActive: false)
        XCTAssertEqual(
            [active, paused].filter(RecordFilter(activity: .active).matches(subscription:)).map(\.name),
            ["Music"]
        )
        XCTAssertEqual(
            [active, paused].filter(RecordFilter(activity: .paused).matches(subscription:)).map(\.name),
            ["Cloud"]
        )
    }

    private func expense(
        _ title: String,
        category: SpendingCategory = .other,
        note: String = ""
    ) -> Expense {
        Expense(title: title, money: .zero(.krw), spentAt: .now, category: category, note: note)
    }

    private func subscription(_ name: String, isActive: Bool) -> RecurringSubscription {
        RecurringSubscription(
            name: name,
            money: .zero(.krw),
            billingCycle: .monthly,
            startedAt: .now,
            nextRenewalAt: .now,
            isActive: isActive
        )
    }
}
