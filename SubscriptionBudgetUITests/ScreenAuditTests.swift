import XCTest

final class ScreenAuditTests: XCTestCase {
    private var app: XCUIApplication!
    private var findings: [String] = []

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["UITEST_STORE"] = "\(UUID().uuidString).store"
        app.launchEnvironment["UITEST_SAMPLE_RECORDS"] = "1"
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
    }

    func testScreensInLightMode() throws {
        try auditEveryScreen("light")
    }

    func testScreensInDarkMode() throws {
        XCUIDevice.shared.appearance = .dark
        try auditEveryScreen("dark")
    }

    func testScreensWithLargestText() throws {
        app.launchArguments += [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ]
        try auditEveryScreen("largest text")
    }

    private func auditEveryScreen(_ variant: String) throws {
        app.launch()
        XCTAssertTrue(app.navigationBars["월간 요약"].appears(within: 20))
        try audit("summary", variant)
        if variant == "largest text" {
            app.swipeUp()
            try audit("summary scrolled", variant)
            app.swipeDown()
        }

        app.navigationBars.buttons["예산"].tap()
        XCTAssertTrue(app.navigationBars["카테고리 예산"].appears(within: 10))
        try audit("budgets", variant)
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "식비")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["식비 예산"].appears(within: 10))
        try audit("budget form", variant)
        app.navigationBars.buttons["취소"].tap()

        app.tabBars.buttons["구독"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Music")).firstMatch
        XCTAssertTrue(row.appears(within: 10))
        try audit("subscriptions", variant)
        row.tap()
        XCTAssertTrue(app.navigationBars["구독 편집"].appears(within: 10))
        try audit("subscription form", variant)
        app.navigationBars.buttons["취소"].tap()

        app.tabBars.buttons["지출"].tap()
        XCTAssertTrue(app.navigationBars["지출"].appears(within: 10))
        try audit("expenses", variant)

        app.tabBars.buttons["월별"].tap()
        XCTAssertTrue(app.navigationBars["월별 고정 지출"].appears(within: 10))
        try audit("monthly list", variant)
        app.buttons["캘린더"].tap()
        try audit("calendar", variant)
        if variant == "largest text" {
            app.swipeUp()
            try audit("calendar scrolled", variant)
        }

        XCTAssertTrue(findings.isEmpty, "\n" + findings.joined(separator: "\n"))
    }

    private func audit(_ screen: String, _ variant: String) throws {
        try app.performAccessibilityAudit { issue in
            let element = issue.element.map { "\($0.elementType.rawValue) '\($0.label)' \($0.frame)" }
            let line = "[\(variant)] \(screen): \(issue.compactDescription) | \(element ?? "no element")"
                + " | \(issue.detailedDescription)"
            print("AUDIT \(line)")
            self.findings.append(line)
            return true
        }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "\(variant) \(screen)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
