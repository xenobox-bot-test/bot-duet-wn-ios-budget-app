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

    func testYearSummaryOpensWhereverItIsHittable() {
        let year = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "년 요약")).firstMatch
        let screen = app.navigationBars["1년 요약"]
        let tabs = app.tabBars.firstMatch.frame
        print("POSITION tabs \(tabs) buttons \(app.tabBars.buttons.allElementsBoundByIndex.map(\.frame))")
        for _ in 0..<6 where !(year.exists && year.frame.midY < tabs.minY) {
            app.swipeUp(velocity: .slow)
        }
        for round in 0..<26 {
            let target = tabs.minY - 60 + Double(round) * 5
            for _ in 0..<3 where abs(year.frame.midY - target) > 2 {
                move(by: target - year.frame.midY)
            }
            let frame = year.frame
            let isHittable = year.isHittable
            guard isHittable else {
                print("POSITION \(round) midY \(frame.midY) not hittable")
                continue
            }
            year.tap()
            let opened = screen.appears(within: 3)
            print("POSITION \(round) midY \(frame.midY) opened \(opened)")
            if opened {
                screen.buttons.firstMatch.tap()
                XCTAssertTrue(app.navigationBars["월간 요약"].appears(within: 10))
            } else {
                note("year summary at \(frame) of \(tabs)")
            }
        }
        XCTAssertTrue(lost.isEmpty, lost.joined(separator: "\n"))
    }

    func testFirstEditIsSavedAfterEveryLaunch() {
        for round in 0..<14 {
            if round > 0 {
                app.terminate()
                app.launchEnvironment["UITEST_STORE"] = "\(UUID().uuidString).store"
                app.launch()
            }
            let category = app.buttons
                .matching(NSPredicate(format: "label CONTAINS %@", "한도 ₩100,000, ₩15,000 남음"))
                .firstMatch
            for _ in 0..<6 where !(category.exists && category.isHittable) {
                app.swipeUp()
            }
            category.tap()
            let lunch = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "점심")).firstMatch
            XCTAssertTrue(lunch.appears(within: 10))
            lunch.tap()
            let amount = app.textFields["금액"]
            XCTAssertTrue(amount.appears(within: 10))
            amount.tap()
            amount.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "120000")
            app.navigationBars.buttons["저장"].tap()
            let saved = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS %@", "₩20,000 초과"))
                .firstMatch
            if !saved.appears(within: 5) {
                let isOpen = app.navigationBars["지출 편집"].exists
                note("edit \(round) form open: \(isOpen), field \(isOpen ? "\(amount.value ?? "")" : "")")
            }
        }
        XCTAssertTrue(lost.isEmpty, lost.joined(separator: "\n"))
    }

    private func move(by distance: Double) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
        start.press(
            forDuration: 0.1,
            thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance)),
            withVelocity: .slow,
            thenHoldForDuration: 0.3
        )
    }

    private func note(_ text: String) {
        lost.append(text)
        print("LOST \(text)\n\(app.debugDescription)")
    }
}
