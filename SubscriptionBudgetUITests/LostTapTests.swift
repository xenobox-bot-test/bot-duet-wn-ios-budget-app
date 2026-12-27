import XCTest

final class LostTapTests: XCTestCase {
    private var app: XCUIApplication!
    private var lost: [String] = []

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["UITEST_STORE"] = "\(UUID().uuidString).store"
        app.launchEnvironment["UITEST_SAMPLE_RECORDS"] = "1"
        app.launch()
    }

    func testYearSummaryOpensEveryTime() {
        let year = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "년 요약")).firstMatch
        let screen = app.navigationBars["1년 요약"]
        for round in 0..<40 {
            drag(from: 0.3, to: 0.8)
            for _ in 0..<4 where !(year.exists && year.isHittable) {
                drag(from: 0.8, to: 0.2)
            }
            let before = "\(year.frame)"
            year.tap()
            if !screen.appears(within: 5) {
                note("year summary \(round) \(before) now \(year.frame)")
                year.tap()
                print("LOST second tap opened: \(screen.appears(within: 5))")
            }
            if screen.exists { screen.buttons.firstMatch.tap() }
            XCTAssertTrue(app.navigationBars["월간 요약"].appears(within: 10))
        }
        XCTAssertTrue(lost.isEmpty, lost.joined(separator: "\n"))
    }

    func testEditedAmountIsSavedEveryTime() {
        let category = app.buttons
            .matching(NSPredicate(format: "label CONTAINS %@", "한도 ₩100,000"))
            .firstMatch
        for _ in 0..<6 where !(category.exists && category.isHittable) {
            app.swipeUp()
        }
        category.tap()
        let lunch = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "점심")).firstMatch
        XCTAssertTrue(lunch.appears(within: 10))
        for round in 0..<20 {
            let value = round.isMultiple(of: 2) ? "120000" : "85000"
            let shown = round.isMultiple(of: 2) ? "₩120,000" : "₩85,000"
            lunch.tap()
            let amount = app.textFields["금액"]
            XCTAssertTrue(amount.appears(within: 10))
            amount.tap()
            amount.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6) + value)
            app.navigationBars.buttons["저장"].tap()
            let saved = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", shown)).firstMatch
            if !saved.appears(within: 5) {
                let isOpen = app.navigationBars["지출 편집"].exists
                note("edit \(round) form open: \(isOpen), field \(isOpen ? "\(amount.value ?? "")" : "")")
                if isOpen {
                    app.navigationBars.buttons["저장"].tap()
                    print("LOST second tap saved: \(saved.appears(within: 5))")
                }
            }
        }
        XCTAssertTrue(lost.isEmpty, lost.joined(separator: "\n"))
    }

    private func drag(from start: Double, to end: Double) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: start)).press(
            forDuration: 0.05,
            thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: end)),
            withVelocity: .fast,
            thenHoldForDuration: 0.1
        )
    }

    private func note(_ text: String) {
        lost.append(text)
        print("LOST \(text)\n\(app.debugDescription)")
    }
}
