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

    func testControlsAreNamedAndLargeEnough() throws {
        app.launch()
        XCTAssertTrue(app.navigationBars["월간 요약"].appears(within: 20))
        try audit("summary")

        app.navigationBars.buttons["예산"].tap()
        XCTAssertTrue(app.navigationBars["카테고리 예산"].appears(within: 10))
        try audit("budgets")
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "식비")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["식비 예산"].appears(within: 10))
        try audit("budget form")
        app.navigationBars.buttons["취소"].tap()

        openSubscriptions()
        try audit("subscriptions")
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Music")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["구독 편집"].appears(within: 10))
        try audit("subscription form", findingHiddenText: false)
        findMissingSubscriptionFields()
        app.navigationBars.buttons["취소"].tap()

        openExpenses()
        try audit("expenses")

        openCalendar()
        try audit("calendar")
        assertNoFindings()
    }

    func testLargestTextIsNotBroken() throws {
        app.launchArguments += [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ]
        app.launch()
        XCTAssertTrue(app.navigationBars["월간 요약"].appears(within: 20))
        app.swipeUp()
        try audit("summary")
        findBrokenAmounts("summary")

        openSubscriptions()
        findBrokenAmounts("subscriptions")
        openExpenses()
        findBrokenAmounts("expenses")

        openCalendar()
        findBrokenDays()
        try audit("calendar")
        assertNoFindings()
    }

    private func openSubscriptions() {
        app.tabBars.buttons["구독"].tap()
        XCTAssertTrue(app.navigationBars["구독 가계부"].appears(within: 10))
    }

    private func openExpenses() {
        app.tabBars.buttons["지출"].tap()
        XCTAssertTrue(app.navigationBars["지출"].appears(within: 10))
    }

    private func openCalendar() {
        app.tabBars.buttons["월별"].tap()
        XCTAssertTrue(app.navigationBars["월별 고정 지출"].appears(within: 10))
        app.buttons["캘린더"].tap()
    }

    private func findBrokenAmounts(_ screen: String) {
        let singleLine = 64.0
        for text in app.staticTexts.allElementsBoundByIndex
        where text.label.hasPrefix("₩") && !text.label.contains("+") && text.frame.height > singleLine * 1.5 {
            findings.append("\(screen): '\(text.label)' is broken into lines \(text.frame)")
        }
    }

    private func findBrokenDays() {
        let days = app.buttons.matching(NSPredicate(format: "value BEGINSWITH %@", "결제"))
        let short = days.element(boundBy: 4).frame.height
        let long = days.element(boundBy: 24).frame.height
        if short == 0 || abs(long - short) > 1 {
            findings.append("calendar: day heights \(short) and \(long)")
        }
    }

    private func findMissingSubscriptionFields() {
        for label in ["통화", "분류", "주기", "시작일", "다음 결제일", "사용 중", "결제 알림", "지난 기록도 바꾸기"]
        where !element(containing: label).exists {
            findings.append("subscription form: '\(label)' has no element")
        }
        app.swipeUp()
        if !element(containing: "이번 달부터 적용하고 지난달까지는 그대로 둬요").appears(within: 10) {
            findings.append("subscription form: the explanation has no element")
        }
    }

    private func element(containing label: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", label))
            .firstMatch
    }

    private func audit(_ screen: String, findingHiddenText: Bool = true) throws {
        var types: XCUIAccessibilityAuditType = [
            .hitRegion, .sufficientElementDescription, .trait, .textClipped
        ]
        if findingHiddenText {
            types.insert(.elementDetection)
        }
        try app.performAccessibilityAudit(for: types) { issue in
            if issue.auditType == .textClipped, issue.element?.elementType == .searchField { return true }
            let element = issue.element.map { "'\($0.label)' \($0.frame)" } ?? "no element"
            self.findings.append("\(screen): \(issue.compactDescription) \(element)")
            return true
        }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = screen
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func assertNoFindings() {
        XCTAssertTrue(findings.isEmpty, "\n" + findings.joined(separator: "\n"))
    }
}
