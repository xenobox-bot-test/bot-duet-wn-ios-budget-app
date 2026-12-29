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
}
