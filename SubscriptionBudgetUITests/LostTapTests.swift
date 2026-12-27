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
            let target = tabs.minY - 26 + Double(round) * 6
            for _ in 0..<5 where abs(year.frame.midY - target) > 3 {
                let distance = target - year.frame.midY
                if abs(distance) < 30 {
                    move(by: -60)
                } else {
                    move(by: distance + (distance > 0 ? 10 : -10))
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
