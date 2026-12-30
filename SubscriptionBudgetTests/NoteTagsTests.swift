import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class NoteTagsTests: XCTestCase {
    func testTagsAreWordsThatStartWithAHash() {
        XCTAssertEqual(NoteTags.tags(in: "숙소 #제주여행 #2026_겨울, 둘이서"), ["#제주여행", "#2026_겨울"])
        XCTAssertEqual(NoteTags.tags(in: "#Trip.\n#선물"), ["#Trip", "#선물"])
        for note in ["", "숙소", "# 여행", "#", "#!", "a#b", "example.com/#top"] {
            XCTAssertEqual(NoteTags.tags(in: note), [], note)
        }
    }

    func testTheSameTagIsListedOnce() {
        XCTAssertEqual(
            NoteTags.distinct(in: ["#Trip 항공권", "#선물", "#trip 숙소", "＃ＴＲＩＰ", "메모"]),
            NoteTags.distinct(in: ["#선물", "#Trip"])
        )
        XCTAssertEqual(NoteTags.distinct(in: ["메모", ""]), [])
    }

    func testFilterFindsOnlyTheWholeTag() {
        let expenses = ["#제주 항공권", "숙소 #제주", "#제주여행", "제주", ""].map {
            Expense(
                title: "x",
                money: Money(minorUnits: 1_000, currency: .krw),
                spentAt: Date(timeIntervalSince1970: 0),
                note: $0
            )
        }
        let filter = RecordFilter(tag: "#제주")
        XCTAssertTrue(filter.isNarrowing)
        XCTAssertEqual(filter.expenses(in: expenses).map(\.note), ["#제주 항공권", "숙소 #제주"])
        XCTAssertEqual(
            RecordFilter(query: "숙소", tag: "#제주").expenses(in: expenses).map(\.note),
            ["숙소 #제주"]
        )
    }

    func testRecentTagsAreOfferedUntilTheyAreWritten() {
        let recent = NoteTags.recent(in: ["저녁 #제주", "#회사 #제주", "#Trip", "#trip"])
        XCTAssertEqual(recent, ["#제주", "#회사", "#Trip"])
        XCTAssertEqual(NoteTags.suggestions(for: "", from: recent), recent)
        XCTAssertEqual(NoteTags.suggestions(for: "점심 #제주", from: recent), ["#회사", "#Trip"])
        XCTAssertEqual(NoteTags.suggestions(for: "#", from: recent), recent)
        XCTAssertEqual(NoteTags.suggestions(for: "점심 #tR", from: recent), ["#Trip"])
        XCTAssertEqual(NoteTags.suggestions(for: "#없는태그", from: recent), [])
        XCTAssertEqual(NoteTags.suggestions(for: "", from: recent, limit: 2), ["#제주", "#회사"])
        XCTAssertEqual(NoteTags.suggestions(for: "점심", from: []), [])
    }

    func testAddingATagKeepsTheNoteAndFinishesATypedTag() {
        let recent = ["#제주", "#제주여행", "#회사"]
        for (note, tag, expected) in [
            ("", "#제주", "#제주 "),
            ("점심", "#제주", "점심 #제주 "),
            ("점심 ", "#제주", "점심 #제주 "),
            ("점심 #제", "#제주여행", "점심 #제주여행 "),
            ("점심 #", "#회사", "점심 #회사 "),
            ("점심 #제주", "#회사", "점심 #제주 #회사 "),
            ("점심 #제주", "#제주여행", "점심 #제주 #제주여행 "),
            ("점심\n#제", "#제주", "점심\n#제주 ")
        ] {
            XCTAssertEqual(NoteTags.adding(tag, to: note, known: recent), expected, note)
        }
    }

    func testTagsComeFromTheNewestExpensesAndSubscriptions() throws {
        let container = try AppStore.openInMemory()
        let context = container.mainContext
        for (days, note) in [(1, "#오래된"), (3, "점심 #새로운"), (2, ""), (2, "메모")] {
            context.insert(
                Expense(
                    title: "x",
                    money: Money(minorUnits: 1_000, currency: .krw),
                    spentAt: Date(timeIntervalSince1970: Double(days) * 86_400),
                    note: note
                )
            )
        }
        context.insert(
            RecurringSubscription(
                name: "Music",
                money: Money(minorUnits: 1_000, currency: .krw),
                billingCycle: .monthly,
                startedAt: Date(timeIntervalSince1970: 0),
                nextRenewalAt: Date(timeIntervalSince1970: 0),
                note: "#가족"
            )
        )
        try context.save()
        XCTAssertEqual(try RecentTags(context: context).fromExpenses(), ["#새로운", "#오래된", "#가족"])
        XCTAssertEqual(try RecentTags(context: context).fromSubscriptions(), ["#가족", "#새로운", "#오래된"])
    }

    func testATypedNameBecomesATag() {
        for (text, tag) in [("여행", "#여행"), (" #제주 여행 ", "#제주여행"), ("＃Trip!", "#Trip"), ("##회사", "#회사")] {
            XCTAssertEqual(NoteTags.tag(named: text), tag, text)
        }
        for text in ["", " ", "#", "!"] {
            XCTAssertNil(NoteTags.tag(named: text), text)
        }
    }

    func testTagIsAttachedOnceAndTakenBack() throws {
        let container = try AppStore.openInMemory()
        let store = ExpenseStore(context: container.mainContext)
        let notes = ["", "숙소", "항공권 #제주"]
        let expenses = try notes.map { note in
            try store.add(
                ValidExpense(
                    title: "x",
                    money: Money(minorUnits: 1_000, currency: .krw),
                    spentAt: Date(timeIntervalSince1970: 0),
                    category: .other,
                    note: note
                )
            )
        }
        let tagged = try store.attach("#제주", to: expenses)
        XCTAssertEqual(tagged.count, 2)
        XCTAssertEqual(expenses.map(\.note), ["#제주", "숙소 #제주", "항공권 #제주"])
        XCTAssertEqual(try store.attach("#제주", to: expenses).count, 0)
        try store.detach(tagged)
        XCTAssertEqual(expenses.map(\.note), notes)
    }
}
