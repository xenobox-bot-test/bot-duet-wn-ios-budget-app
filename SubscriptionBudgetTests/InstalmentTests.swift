import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class InstalmentTests: XCTestCase {
    private let locale = Locale(identifier: "ko_KR")
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        return calendar
    }

    func testSharesAddUpAndTheFirstTakesTheRemainder() {
        XCTAssertEqual(
            Money(minorUnits: 100_000, currency: .krw).split(into: 3).map(\.minorUnits),
            [33_334, 33_333, 33_333]
        )
        XCTAssertEqual(Money(minorUnits: 1_000, currency: .usd).split(into: 1).map(\.minorUnits), [1_000])
        for count in ExpenseDraft.instalmentChoices {
            let shares = Money(minorUnits: 1_234_567, currency: .krw).split(into: count)
            XCTAssertEqual(shares.count, count)
            XCTAssertEqual(shares.map(\.minorUnits).reduce(0, +), 1_234_567)
        }
    }

    func testEachMonthGetsOnePartOnTheSameOrLastDay() throws {
        var draft = makeDraft(amount: "90000", on: day(2027, 1, 31))
        draft.instalments = 3
        draft.note = "카드"
        draft.receipt = Data([1])
        let parts = try draft.validatedInstalments(calendar: calendar, locale: locale)
        XCTAssertEqual(parts.map(\.title), ["노트북 1/3", "노트북 2/3", "노트북 3/3"])
        XCTAssertEqual(parts.map(\.spentAt), [day(2027, 1, 31), day(2027, 2, 28), day(2027, 3, 31)])
        XCTAssertEqual(parts.map(\.money.minorUnits), [30_000, 30_000, 30_000])
        XCTAssertEqual(parts.map(\.note), ["카드", "카드", "카드"])
        XCTAssertEqual(parts.map { $0.receipt != nil }, [true, false, false])
    }

    func testPayingAtOnceKeepsTheExpenseAsWritten() throws {
        let draft = makeDraft(amount: "90000", on: day(2027, 1, 31))
        XCTAssertEqual(
            try draft.validatedInstalments(calendar: calendar, locale: locale),
            [try draft.validated(locale: locale)]
        )
    }

    func testAnAmountTooSmallToSplitIsRejected() {
        var draft = makeDraft(amount: "2", on: day(2027, 1, 1))
        draft.instalments = 3
        XCTAssertThrowsError(try draft.validatedInstalments(calendar: calendar, locale: locale)) {
            XCTAssertEqual($0 as? ExpenseDraftError, .invalidAmount)
        }
        XCTAssertEqual(draft.next.instalments, 1)
        XCTAssertEqual(draft.repeated(on: day(2027, 2, 1)).instalments, 1)
        XCTAssertEqual(draft.repeated(on: day(2027, 2, 1)).title, draft.title)
        XCTAssertEqual(draft.repeated(on: day(2027, 2, 1), named: "Phone").title, "Phone")
    }

    func testLaterMonthsAreKeptApartFromThisMonth() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        var draft = makeDraft(amount: "90000", on: day(2027, 1, 31))
        draft.instalments = 3
        try store.add(draft.validatedInstalments(calendar: calendar, locale: locale), calendar: calendar)
        let expenses = try container.mainContext.fetch(
            FetchDescriptor<Expense>(sortBy: [SortDescriptor(\.spentAt)])
        )
        let january = UpcomingExpenses(expenses, today: day(2027, 1, 1), calendar: calendar)
        XCTAssertEqual(january.untilThisMonth.map(\.title), ["노트북 1/3"])
        XCTAssertEqual(january.later.map(\.title), ["노트북 2/3", "노트북 3/3"])
        let march = UpcomingExpenses(expenses, today: day(2027, 3, 1), calendar: calendar)
        XCTAssertEqual(march.untilThisMonth.count, 3)
        XCTAssertTrue(march.later.isEmpty)
    }

    func testInstalmentPartIsReadFromTheTitle() {
        for (title, name, part) in [
            ("노트북 1/3", "노트북", " 1/3"),
            (" 새 노트북 12/12 ", "새 노트북", " 12/12"),
            ("노트북", "노트북", ""),
            ("편의점 24/7", "편의점 24/7", ""),
            ("피자 0/2", "피자 0/2", ""),
            ("피자 1/1", "피자 1/1", ""),
            ("피자 1/2/3", "피자 1/2/3", ""),
            ("1/3", "1/3", ""),
            ("", "", "")
        ] {
            let parsed = InstalmentTitle(title)
            XCTAssertEqual(parsed.name, name, title)
            XCTAssertEqual(parsed.part, part, title)
        }
    }

    func testInstalmentsAreSuggestedAddedUpAndRenamedAsOneThing() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        var draft = makeDraft(amount: "90000", on: day(2027, 1, 31))
        draft.instalments = 3
        let parts = try draft.validatedInstalments(calendar: calendar, locale: locale)
        try store.add(parts, calendar: calendar)
        XCTAssertEqual(try store.titles(like: "노트"), ["노트북"])
        let most = try TitleSpending.most(in: parts)
        XCTAssertEqual(most.map(\.title), ["노트북"])
        XCTAssertEqual(most.map(\.money.minorUnits), [90_000])

        let sorted = FetchDescriptor<Expense>(sortBy: [SortDescriptor(\.spentAt)])
        let expenses = try container.mainContext.fetch(sorted)
        XCTAssertEqual(ExpenseGroup.groups(of: expenses, by: .titles, calendar: calendar).count, 1)
        try store.rename(expenses, to: "맥북")
        XCTAssertEqual(expenses.map(\.title), ["맥북 1/3", "맥북 2/3", "맥북 3/3"])
    }

    private func makeDraft(amount: String, on date: Date) -> ExpenseDraft {
        var draft = ExpenseDraft(today: date)
        draft.title = "노트북"
        draft.amountText = amount
        return draft
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .distantPast
    }
}
