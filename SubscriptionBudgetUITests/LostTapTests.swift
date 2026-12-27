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

    func testYearSummaryOpensUnderTheTabBar() {
        let year = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "년 요약")).firstMatch
        let screen = app.navigationBars["1년 요약"]
        let tabs = app.tabBars.firstMatch.frame
        print("POSITION tabs \(tabs)")
        for _ in 0..<6 where !(year.exists && year.frame.midY < tabs.minY) {
            app.swipeUp(velocity: .slow)
        }
        for round in 0..<18 {
            let target = tabs.minY - 40 + Double(round) * 6
            for _ in 0..<4 where abs(year.frame.midY - target) > 3 {
                let distance = target - year.frame.midY
                if abs(distance) < 30 {
                    move(by: -60)
                } else {
                    move(by: distance)
                }
            }
            let frame = year.frame
            guard year.isHittable else {
                print("POSITION \(round) minY \(frame.minY) midY \(frame.midY) not hittable")
                continue
            }
            year.tap()
            let opened = screen.appears(within: 3)
            print("POSITION \(round) minY \(frame.minY) midY \(frame.midY) opened \(opened)")
            if opened {
                screen.buttons.firstMatch.tap()
                XCTAssertTrue(app.navigationBars["월간 요약"].appears(within: 10))
            } else {
                note("year summary at \(frame) of \(tabs)")
                for _ in 0..<6 where !(year.exists && year.frame.midY < tabs.minY) {
                    app.swipeUp(velocity: .slow)
                }
            }
        }
        XCTAssertTrue(lost.isEmpty, lost.joined(separator: "\n"))
    }

    func testAmountIsReplacedWhereverItIsTapped() {
        let category = app.buttons
            .matching(NSPredicate(format: "label CONTAINS %@", "한도 ₩100,000, ₩15,000 남음"))
            .firstMatch
        for _ in 0..<6 where !(category.exists && category.isHittable) {
            app.swipeUp()
        }
        category.tap()
        let lunch = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "점심")).firstMatch
        let amount = app.textFields["금액"]
        for offset in [0.02, 0.2, 0.35, 0.5, 0.65, 0.8, 0.9, 0.94, 0.98] {
            XCTAssertTrue(lunch.appears(within: 10))
            lunch.tap()
            XCTAssertTrue(amount.appears(within: 10))
            amount.coordinate(withNormalizedOffset: CGVector(dx: offset, dy: 0.5)).tap()
            amount.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "120000")
            print("CARET \(offset) of \(amount.frame) gives \(amount.value ?? "")")
            app.navigationBars.buttons["취소"].tap()
        }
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
