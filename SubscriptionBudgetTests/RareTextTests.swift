import XCTest
@testable import SubscriptionBudget

@MainActor
final class RareTextTests: XCTestCase {
    func testDifficultFieldsSurviveACSVReader() {
        let fields = [
            "\"", "\"\"", ",", "a\nb", "a\rb", "a\r\nb", "끝\n", " 앞뒤 ", "'quoted'", "탭\t안",
            "점심 🍱", "점심".decomposedStringWithCanonicalMapping, ""
        ]
        let document = CSVDocument(header: ["a"], rows: fields.map { [$0, "x"] })
        XCTAssertEqual(read(document.text).dropFirst().map(\.first), fields)
    }

    func testFormulasAreNeutralizedInsideQuotedFields() {
        for name in ["=HYPERLINK(\"http://x\",\"y\")", "+1,2", "-2\n3", "@SUM(1)"] {
            let document = CSVDocument(header: ["a"], rows: [[name]])
            XCTAssertEqual(read(document.text).last, ["'" + name])
        }
    }

    func testSearchTreatsComposedAndDecomposedHangulAlike() {
        let decomposed = "점심".decomposedStringWithCanonicalMapping
        XCTAssertTrue(RecordFilter(query: decomposed).matches(expense: expense("회사 점심")))
        XCTAssertTrue(RecordFilter(query: "점심").matches(expense: expense("회사 " + decomposed)))
        XCTAssertFalse(RecordFilter(query: "저녁").matches(expense: expense("회사 " + decomposed)))
    }

    func testSearchIgnoresCaseWidthAndAccents() {
        XCTAssertTrue(RecordFilter(query: "MUSIC").matches(expense: expense("Apple music")))
        XCTAssertTrue(RecordFilter(query: "cafe").matches(expense: expense("CAFÉ")))
        XCTAssertTrue(RecordFilter(query: "ｍｕｓｉｃ").matches(expense: expense("Music")))
        XCTAssertTrue(RecordFilter(query: "\u{3000}music\u{3000}").matches(expense: expense("Music")))
    }

    private func expense(_ title: String) -> Expense {
        Expense(title: title, money: .zero(.krw), spentAt: .now)
    }

    private func read(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = String.UnicodeScalarView()
        var isQuoted = false
        var scalars = Array(text.unicodeScalars)[...]
        while let scalar = scalars.popFirst() {
            if isQuoted {
                if scalar != "\"" {
                    field.append(scalar)
                } else if scalars.first == "\"" {
                    field.append(scalars.removeFirst())
                } else {
                    isQuoted = false
                }
            } else if scalar == "\"" {
                isQuoted = true
            } else if scalar == "," {
                row.append(String(field))
                field = .init()
            } else if scalar == "\r", scalars.first == "\n" {
                scalars.removeFirst()
                row.append(String(field))
                rows.append(row)
                row = []
                field = .init()
            } else {
                field.append(scalar)
            }
        }
        return rows
    }
}
