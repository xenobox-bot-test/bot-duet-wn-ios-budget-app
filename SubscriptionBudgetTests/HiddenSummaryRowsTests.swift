import XCTest
@testable import SubscriptionBudget

final class HiddenSummaryRowsTests: XCTestCase {
    func testEveryRowIsShownAtFirst() {
        let rows = HiddenSummaryRows()
        for row in SummaryRow.allCases {
            XCTAssertTrue(rows.shows(row), row.rawValue)
        }
        XCTAssertEqual(rows.rawValue, "")
    }

    func testHiddenRowsSurviveStoringAndComeBack() throws {
        var rows = HiddenSummaryRows()
        rows.set(.noSpendDays, isShown: false)
        rows.set(.spentToday, isShown: false)
        var stored = try XCTUnwrap(HiddenSummaryRows(rawValue: rows.rawValue))
        XCTAssertEqual(stored, rows)
        XCTAssertFalse(stored.shows(.noSpendDays))
        XCTAssertFalse(stored.shows(.spentToday))
        XCTAssertTrue(stored.shows(.forecast))
        stored.set(.noSpendDays, isShown: true)
        stored.set(.spentToday, isShown: true)
        XCTAssertEqual(stored, HiddenSummaryRows())
    }

    func testUnknownNamesDoNotLoseTheOthers() throws {
        let rows = try XCTUnwrap(HiddenSummaryRows(rawValue: "removedRow,forecast"))
        XCTAssertFalse(rows.shows(.forecast))
        XCTAssertTrue(rows.shows(.spentThisWeek))
        XCTAssertEqual(rows.rawValue, "forecast")
    }
}
