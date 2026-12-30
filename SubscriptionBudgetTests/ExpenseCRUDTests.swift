import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class ExpenseCRUDTests: XCTestCase {
    private let locale = Locale(identifier: "ko_KR")
    private let today = Date(timeIntervalSince1970: 1_798_182_000)
    private var verificationContext: ModelContext?

    func testDraftRejectsInvalidInput() {
        var untitled = validDraft()
        untitled.title = "\n"
        XCTAssertThrowsError(try untitled.validated(locale: locale)) { error in
            XCTAssertEqual(error as? ExpenseDraftError, .emptyTitle)
        }
        var free = validDraft()
        free.amountText = "0"
        XCTAssertThrowsError(try free.validated(locale: locale)) { error in
            XCTAssertEqual(error as? ExpenseDraftError, .invalidAmount)
        }
    }

    func testAddAndEditPersistEveryField() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let expense = try store.add(validDraft().validated(locale: locale))

        var draft = try ExpenseDraft(expense: expense, calendar: .current, locale: locale)
        XCTAssertEqual(draft.title, "점심")
        draft.title = "Book"
        draft.currency = .usd
        draft.amountText = "15.25"
        draft.spentAt = today.addingTimeInterval(-86_400)
        draft.category = .productivity
        draft.note = "gift"
        try store.update(expense, with: draft.validated(locale: locale))

        let all = try fetch(container)
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(
            try ExpenseDraft(expense: XCTUnwrap(all.first), calendar: .current, locale: locale),
            draft
        )
    }

    func testTitlesWrittenBeforeAreSuggestedFromTheNewest() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let titles = ["Coffee beans", "택시", "Iced coffee", "coffee BEANS", "Coffee cake", "Toffee"]
        for (days, title) in titles.enumerated() {
            try store.add(
                ValidExpense(
                    title: title,
                    money: Money(minorUnits: 4_500, currency: .krw),
                    spentAt: today.addingTimeInterval(Double(days) * -86_400),
                    category: .food,
                    note: ""
                )
            )
        }
        XCTAssertEqual(try store.titles(like: " COFF "), ["Coffee beans", "Iced coffee", "Coffee cake"])
        XCTAssertEqual(try store.titles(like: "coff", limit: 1), ["Coffee beans"])
        XCTAssertEqual(try store.titles(like: "택"), ["택시"])
        XCTAssertEqual(try store.titles(like: "택시"), [])
        XCTAssertEqual(try store.titles(like: "  "), [])
        XCTAssertEqual(try store.titles(like: "버스"), [])
    }

    func testSameExpenseOnTheSameDayIsFound() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        func values(
            _ title: String = "Coffee",
            _ money: Money = Money(minorUnits: 4_500, currency: .krw),
            hours: Double = 0
        ) -> ValidExpense {
            ValidExpense(
                title: title,
                money: money,
                spentAt: today.addingTimeInterval(hours * 3_600),
                category: .food,
                note: ""
            )
        }
        XCTAssertFalse(try store.isRecorded(values(), calendar: calendar))
        try store.add(values(), calendar: calendar)

        XCTAssertTrue(try store.isRecorded(values(" coffee ", hours: 7), calendar: calendar))
        XCTAssertFalse(try store.isRecorded(values(hours: 8), calendar: calendar))
        XCTAssertFalse(try store.isRecorded(values("Tea"), calendar: calendar))
        XCTAssertFalse(
            try store.isRecorded(
                values("Coffee", Money(minorUnits: 4_600, currency: .krw)), calendar: calendar
            )
        )
        XCTAssertFalse(
            try store.isRecorded(
                values("Coffee", Money(minorUnits: 4_500, currency: .usd)), calendar: calendar
            )
        )
    }

    func testMovingChangesOnlyTheCategoryOfChosenExpenses() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let expenses = try (0..<3).map { _ in try store.add(validDraft().validated(locale: locale)) }
        let before = expenses.map(\.category)

        try store.move(Array(expenses.prefix(2)), to: .health)

        let saved = try fetch(container)
        XCTAssertEqual(saved.filter { $0.category == .health }.count, 2)
        XCTAssertEqual(saved.first { $0.id == expenses[2].id }?.category, before[2])
        XCTAssertNotEqual(before[2], .health)
        XCTAssertEqual(Set(saved.map(\.title)), ["점심"])
    }

    func testMovingBackRestoresEachCategoryAndSkipsDeletedExpenses() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let expenses = try (0..<4).map { _ in try store.add(validDraft().validated(locale: locale)) }
        try store.move([expenses[1]], to: .transport)
        try store.move([expenses[3]], to: .health)
        let before = expenses.map(\.category)

        let moved = try store.move(expenses, to: .health)
        XCTAssertEqual(moved.count, 3)
        XCTAssertNil(moved.previousCodes[expenses[3].id])
        try store.delete([expenses[2]])
        try store.moveBack(moved)

        let saved = try fetch(container)
        XCTAssertEqual(saved.count, 3)
        for index in [0, 1, 3] {
            XCTAssertEqual(saved.first { $0.id == expenses[index].id }?.category, before[index])
        }
    }

    func testRenamingChangesOnlyTheTitleOfChosenExpenses() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let expenses = try (0..<3).map { _ in try store.add(validDraft().validated(locale: locale)) }
        let amounts = expenses.map(\.amountMinorUnits)

        try store.rename(Array(expenses.prefix(2)), to: " 회사 점심\n")

        XCTAssertEqual(expenses.map(\.title), ["회사 점심", "회사 점심", "점심"])
        XCTAssertEqual(expenses.map(\.amountMinorUnits), amounts)
        XCTAssertThrowsError(try store.rename(expenses, to: "  ")) {
            XCTAssertEqual($0 as? ExpenseDraftError, .emptyTitle)
        }
        XCTAssertEqual(Set(try fetch(container).map(\.title)), ["회사 점심", "점심"])
    }

    func testDeleteRemovesOnlySelectedExpense() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let removed = try store.add(validDraft().validated(locale: locale))
        let kept = try store.add(validDraft().validated(locale: locale))
        let keptIdentifier = kept.id

        try store.delete([removed])

        XCTAssertEqual(try fetch(container).map(\.id), [keptIdentifier])
    }

    func testLastExpenseOfATitleFillsOnlyTheAmount() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let rows: [(String, Int, Currency, TimeInterval)] = [
            ("Coffee", 4_500, .krw, 2_000),
            ("Coffee", 399, .usd, 3_000),
            ("Coffee", 5_000, .krw, 1_000),
            ("Tea", 7_000, .krw, 4_000)
        ]
        for (title, amount, currency, seconds) in rows {
            try store.add(
                ValidExpense(
                    title: title,
                    money: Money(minorUnits: amount, currency: currency),
                    spentAt: Date(timeIntervalSince1970: seconds),
                    category: .food,
                    note: ""
                )
            )
        }
        let last = try XCTUnwrap(try store.lastExpense(titled: " Coffee "))
        XCTAssertEqual(last.money, Money(minorUnits: 399, currency: .usd))
        XCTAssertNil(try store.lastExpense(titled: "Cof"))
        XCTAssertNil(try store.lastExpense(titled: ""))

        var draft = ExpenseDraft(today: Date(timeIntervalSince1970: 9_000))
        draft.title = "Coffee"
        draft.fillAmount(from: last, locale: locale)
        XCTAssertEqual(draft.amountText, "3.99")
        XCTAssertEqual(draft.currency, .usd)
        XCTAssertEqual(draft.spentAt, Date(timeIntervalSince1970: 9_000))
        XCTAssertEqual(draft.category, .other)
    }

    func testRepeatedExpenseIsANewRecordOnThatDay() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        var draft = validDraft()
        draft.note = "gift"
        draft.category = .health
        draft.receipt = Data("photo".utf8)
        let expense = try store.add(draft.validated(locale: locale))
        let day = expense.spentAt.addingTimeInterval(864_000)

        let copy = try ExpenseDraft(expense: expense, calendar: .current, locale: locale).repeated(on: day)
        let repeated = try store.add(copy.validated(locale: locale))

        XCTAssertNotEqual(repeated.id, expense.id)
        XCTAssertEqual(repeated.spentAt, day)
        XCTAssertEqual(try repeated.money(), try expense.money())
        XCTAssertEqual([repeated.title, repeated.note], [expense.title, "gift"])
        XCTAssertEqual(repeated.category, .health)
        XCTAssertEqual(expense.receipt, Data("photo".utf8))
        XCTAssertNil(repeated.receipt)
        XCTAssertEqual(try fetch(container).count, 2)
    }

    func testDraftMovesToARecentDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        func moment(_ month: Int, _ day: Int, _ hour: Int) throws -> Date {
            try XCTUnwrap(
                calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))
            )
        }
        let today = try moment(3, 9, 1)
        var draft = ExpenseDraft(today: today)
        XCTAssertEqual(draft.daysAgo(from: today, calendar: calendar), 0)

        draft.move(toDaysAgo: 2, from: today, calendar: calendar)
        XCTAssertEqual(draft.spentAt, try moment(3, 7, 1))
        XCTAssertEqual(draft.daysAgo(from: today, calendar: calendar), 2)

        draft.spentAt = try moment(3, 10, 0)
        XCTAssertEqual(draft.daysAgo(from: today, calendar: calendar), -1)
        draft.spentAt = try moment(3, 8, 23)
        XCTAssertEqual(draft.daysAgo(from: today, calendar: calendar), 1)
    }

    func testNextDraftKeepsOnlyTheDayAndTheCurrency() {
        var draft = ExpenseDraft(today: Date(timeIntervalSince1970: 1_000))
        draft.title = "Coffee"
        draft.amountText = "4.50"
        draft.currency = .usd
        draft.category = .food
        draft.note = "gift"

        var expected = ExpenseDraft(today: Date(timeIntervalSince1970: 1_000))
        expected.currency = .usd
        XCTAssertEqual(draft.next, expected)
        XCTAssertTrue(draft.next.isUntouched)
    }

    func testDeletedExpenseComesBackUnchanged() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        var draft = validDraft()
        draft.note = "gift"
        draft.category = .health
        draft.receipt = Data("photo".utf8)
        let expense = try store.add(draft.validated(locale: locale))
        expense.timeZoneIdentifier = "America/Los_Angeles"
        expense.currencyCode = "XXX"
        try container.mainContext.save()
        let before = DeletedExpense(expense)

        let deleted = try store.delete([expense])
        XCTAssertEqual(deleted, [before])
        XCTAssertEqual(deleted.first?.receipt, Data("photo".utf8))
        XCTAssertTrue(try fetch(container).isEmpty)

        try store.restore(deleted)
        XCTAssertEqual(try fetch(container).map(DeletedExpense.init), [before])
    }

    func testRestoringKeepsARecordThatIsAlreadyBack() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let deleted = try store.delete([store.add(validDraft().validated(locale: locale))])
        try store.restore(deleted)
        let restored = try XCTUnwrap(
            container.mainContext.fetch(FetchDescriptor<Expense>()).first
        )
        restored.title = "Edited"
        try container.mainContext.save()

        try store.restore(deleted)
        XCTAssertEqual(try fetch(container).map(\.title), ["Edited"])
    }

    func testLargestOrderKeepsCurrenciesApart() throws {
        let records: [(String, Int, String, Double)] = [
            ("a", 500, "KRW", 0), ("b", 9_000, "KRW", 1), ("c", 500, "KRW", 2),
            ("d", 99_999, "USD", 3), ("e", 1, "XXX", 4), ("g", 500, "KRW", 2)
        ]
        let expenses = records.map { title, amount, code, day in
            let expense = Expense(
                title: title,
                money: Money(minorUnits: amount, currency: .krw),
                spentAt: Date(timeIntervalSince1970: day * 86_400)
            )
            expense.currencyCode = code
            return expense
        }

        let groups = ExpenseGroup.groups(of: expenses, by: .largest, calendar: .current)

        XCTAssertEqual(groups.map(\.kind), [.currency("KRW"), .currency("USD"), .currency("XXX")])
        XCTAssertEqual(groups.map { $0.expenses.map(\.title) }, [["b", "c", "g", "a"], ["d"], ["e"]])
        XCTAssertEqual(
            ExpenseGroup.groups(of: expenses, by: .newest, calendar: .current).flatMap(\.expenses).count,
            expenses.count
        )
    }

    func testDailyOrderGroupsEachDayWithTheNewestFirst() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        func moment(_ day: Int, _ hour: Int) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour)))
        }
        let expenses = try [("a", 24, 23), ("b", 25, 0), ("c", 25, 9), ("d", 25, 0), ("e", 1, 12)].map {
            try Expense(
                title: $0.0,
                money: Money(minorUnits: 1, currency: .krw),
                spentAt: moment($0.1, $0.2),
                timeZone: calendar.timeZone
            )
        }

        let groups = ExpenseGroup.groups(of: expenses, by: .daily, calendar: calendar)

        let days = try [25, 24, 1].map { try moment($0, 0) }
        XCTAssertEqual(groups.map(\.kind), days.map(ExpenseGroup.Kind.day))
        XCTAssertEqual(groups.map { $0.expenses.map(\.title) }, [["c", "b", "d"], ["a"], ["e"]])
    }

    func testTitleOrderPutsTheLargestTotalFirst() throws {
        let rows: [(String, Int, Currency, Double)] = [
            ("Coffee", 4_000, .krw, 1), ("lunch", 9_000, .krw, 2), ("coffee ", 6_000, .krw, 3),
            ("Book", 99_900, .usd, 4), ("tea", 500, .krw, 5)
        ]
        let expenses = rows.map { title, amount, currency, day in
            Expense(
                title: title,
                money: Money(minorUnits: amount, currency: currency),
                spentAt: today.addingTimeInterval(day * 86_400)
            )
        }

        let groups = ExpenseGroup.groups(of: expenses, by: .titles, calendar: .current)

        XCTAssertEqual(
            groups.map { $0.expenses.map(\.title) }, [["coffee ", "Coffee"], ["lunch"], ["tea"], ["Book"]]
        )
        XCTAssertEqual(groups.first?.kind, .title("coffee"))
        XCTAssertEqual(Set(groups.map(\.id)).count, groups.count)
    }

    func testMonthSectionsAreNewestFirst() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        let days = try [(2026, 11, 30), (2026, 12, 1), (2026, 12, 25), (2025, 12, 31)].map {
            try XCTUnwrap(
                calendar.date(from: DateComponents(year: $0.0, month: $0.1, day: $0.2))
            )
        }
        let sections = MonthSection.group(days, by: { $0 }, calendar: calendar)
        XCTAssertEqual(sections.map(\.elements), [[days[2], days[1]], [days[0]], [days[3]]])
        XCTAssertEqual(sections.first?.month, days[1])
    }

    func testMonthSectionsReadEachDateOnce() throws {
        let calendar = Calendar(identifier: .gregorian)
        let days = (0..<200).map { today.addingTimeInterval(Double(($0 * 37) % 200) * 86_400) }
        var reads = 0
        let sections = MonthSection.group(
            days,
            by: {
                reads += 1
                return $0
            },
            calendar: calendar
        )
        XCTAssertEqual(reads, days.count)
        XCTAssertEqual(sections.flatMap(\.elements), days.sorted(by: >))
        for section in sections {
            XCTAssertTrue(
                section.elements.allSatisfy {
                    calendar.isDate($0, equalTo: section.month, toGranularity: .month)
                }
            )
        }
    }

    private func validDraft() -> ExpenseDraft {
        var draft = ExpenseDraft(today: today)
        draft.title = " 점심 "
        draft.amountText = "9,500"
        draft.category = .food
        return draft
    }

    private func fetch(_ container: ModelContainer) throws -> [Expense] {
        let context = ModelContext(container)
        verificationContext = context
        return try context.fetch(FetchDescriptor<Expense>())
    }
}
