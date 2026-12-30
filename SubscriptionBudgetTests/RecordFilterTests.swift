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
        XCTAssertTrue(RecordFilter(period: .thisMonth).isNarrowing)
        XCTAssertTrue(RecordFilter(hasReceipt: true).isNarrowing)
    }

    func testChosenDaysIncludeBothEndsAndReplaceThePeriod() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        func moment(_ day: Int, _ hour: Int) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour)))
        }
        let expenses = try [(4, 23), (5, 0), (8, 12), (10, 23), (11, 0)].map { day, hour in
            Expense(
                title: "\(day)일",
                money: Money(minorUnits: 100, currency: .krw),
                spentAt: try moment(day, hour),
                timeZone: calendar.timeZone
            )
        }
        var filter = RecordFilter(period: .lastSevenDays)
        filter.days = DayRange(first: try moment(5, 15), last: try moment(10, 9))
        XCTAssertTrue(filter.isNarrowing)
        let today = try moment(29, 9)
        XCTAssertEqual(
            filter.expenses(in: expenses, today: today, calendar: calendar).map(\.title),
            ["5일", "8일", "10일"]
        )
        filter.days = DayRange(first: try moment(10, 9), last: try moment(5, 15))
        XCTAssertEqual(filter.expenses(in: expenses, today: today, calendar: calendar).count, 3)
        filter.days = .thisMonth(today: try moment(8, 1), calendar: calendar)
        XCTAssertEqual(filter.expenses(in: expenses, today: today, calendar: calendar).count, 3)
        filter.days = nil
        XCTAssertTrue(filter.expenses(in: expenses, today: today, calendar: calendar).isEmpty)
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

    func testQueryFindsAmounts() {
        let won = Money(minorUnits: 14_500, currency: .krw)
        for query in ["14500", "14,500", "₩14,500", "14,500원", "145", "１４５００", "점심 14500"] {
            XCTAssertTrue(
                RecordFilter(query: query).matches(expense: expense("점심", money: won)), query
            )
        }
        for query in ["14", "4500", "145000", "14.5", "저녁 14500", "원"] {
            XCTAssertFalse(
                RecordFilter(query: query).matches(expense: expense("점심", money: won)), query
            )
        }
    }

    func testQueryFindsAmountsWithCents() {
        let cents = expense("Book", money: Money(minorUnits: 1_205, currency: .usd))
        XCTAssertTrue(RecordFilter(query: "12.05").matches(expense: cents))
        XCTAssertTrue(RecordFilter(query: "$12.0").matches(expense: cents))
        XCTAssertFalse(RecordFilter(query: "12").matches(expense: cents))
        XCTAssertFalse(RecordFilter(query: "1205").matches(expense: cents))
        let whole = expense("Book", money: Money(minorUnits: 500, currency: .usd))
        XCTAssertTrue(RecordFilter(query: "5").matches(expense: whole))
        let small = expense("Fee", money: Money(minorUnits: 5, currency: .usd))
        XCTAssertTrue(RecordFilter(query: "0.05").matches(expense: small))
    }

    func testQueryFindsSubscriptionAmounts() {
        let record = subscription("Music", isActive: true)
        record.amountMinorUnits = 10_900
        XCTAssertTrue(RecordFilter(query: "10900").matches(subscription: record))
        XCTAssertFalse(RecordFilter(query: "9900").matches(subscription: record))
    }

    func testCategoryAndQueryCombine() {
        let record = expense("점심", category: .food)
        XCTAssertTrue(RecordFilter(query: "점", category: .food).matches(expense: record))
        XCTAssertFalse(RecordFilter(query: "점", category: .health).matches(expense: record))
        XCTAssertFalse(RecordFilter(query: "저녁", category: .food).matches(expense: record))
    }

    func testPeriodIncludesItsFirstMomentAndExcludesTheNextOne() throws {
        let today = try date(2028, 2, 29)
        let periods: [(RecordPeriod, first: Date, next: Date)] = [
            (.lastSevenDays, try date(2028, 2, 23), try date(2028, 3, 1)),
            (.thisMonth, try date(2028, 2, 1), try date(2028, 3, 1)),
            (.lastMonth, try date(2028, 1, 1), try date(2028, 2, 1)),
            (.lastThreeMonths, try date(2027, 12, 1), try date(2028, 3, 1)),
            (.thisYear, try date(2028, 1, 1), try date(2029, 1, 1)),
            (.lastYear, try date(2027, 1, 1), try date(2028, 1, 1))
        ]
        for (period, first, next) in periods {
            let filter = RecordFilter(period: period)
            let found = [
                first.addingTimeInterval(-1), first, next.addingTimeInterval(-1), next
            ].map {
                filter.matches(expense: expense("점심", at: $0), today: today, calendar: calendar)
            }
            XCTAssertEqual(found, [false, true, true, false], "\(period)")
        }
    }

    func testPeriodCombinesWithCategoryAndQuery() throws {
        let today = try date(2027, 3, 31)
        let record = expense("점심", category: .food, at: try date(2027, 2, 28))
        func matches(_ filter: RecordFilter) -> Bool {
            filter.matches(expense: record, today: today, calendar: calendar)
        }
        XCTAssertTrue(matches(RecordFilter(query: "점", category: .food, period: .lastMonth)))
        XCTAssertFalse(matches(RecordFilter(query: "점", category: .food, period: .thisMonth)))
        XCTAssertFalse(matches(RecordFilter(query: "점", category: .health, period: .lastMonth)))
    }

    func testOnlyExpensesWithAReceiptAreFound() {
        let kept = expense("장보기", category: .food)
        kept.receipt = Data([1])
        let other = expense("약값", category: .health)
        other.receipt = Data([2])
        let expenses = [kept, other, expense("점심", category: .food)]
        XCTAssertEqual(RecordFilter(hasReceipt: true).expenses(in: expenses).map(\.title), ["장보기", "약값"])
        XCTAssertEqual(
            RecordFilter(category: .food, hasReceipt: true).expenses(in: expenses).map(\.title),
            ["장보기"]
        )
        XCTAssertEqual(RecordFilter().expenses(in: expenses).count, 3)
    }

    func testSubscriptionsAreFoundByNote() {
        let family = subscription("Music", isActive: true)
        family.note = "가족 요금제"
        XCTAssertTrue(RecordFilter(query: "가족").matches(subscription: family))
        XCTAssertFalse(RecordFilter(query: "가족").matches(subscription: subscription("Cloud", isActive: true)))
    }

    func testSubscriptionsAreGatheredByTag() {
        let shared = subscription("Music", isActive: true)
        shared.note = "부모님도 함께 #가족"
        let similar = subscription("Cloud", isActive: true)
        similar.note = "가족 요금제 #가족사진"
        XCTAssertEqual(
            RecordFilter(tag: "#가족").subscriptions(in: [shared, similar]).map(\.name),
            ["Music"]
        )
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

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .gmt
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    private func expense(
        _ title: String,
        category: SpendingCategory = .other,
        note: String = "",
        money: Money = .zero(.krw),
        at date: Date = .now
    ) -> Expense {
        Expense(
            title: title, money: money, spentAt: date, category: category, note: note, timeZone: calendar.timeZone
        )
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
