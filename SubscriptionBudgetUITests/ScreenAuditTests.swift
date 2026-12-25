import XCTest

final class ScreenAuditTests: XCTestCase {
    private enum TextSize {
        case standard
        case largest
    }

    private static let textTypes: Set<XCUIElement.ElementType> = [.staticText, .button, .other, .cell]

    private var app: XCUIApplication!
    private var textSize = TextSize.standard
    private var findings: [String] = []

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["UITEST_STORE"] = "\(UUID().uuidString).store"
        app.launchEnvironment["UITEST_SAMPLE_RECORDS"] = "1"
        app.launchEnvironment["UITEST_IMPORT_CSV"] = """
        date,title,category,amount,currency,note
        2026-12-01,친구들과 함께 간 주말 저녁 식사,food,1234000,KRW,
        2026-02-30,택시,transport,5000,KRW,
        """
        XCUIDevice.shared.appearance = .light
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
    }

    func testEveryScreenInBothAppearances() throws {
        try checkEveryScreen()
    }

    func testEveryScreenInBothAppearancesWithLargestText() throws {
        textSize = .largest
        app.launchArguments += [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ]
        try checkEveryScreen()
    }

    private func checkEveryScreen() throws {
        app.launch()
        try check("summary", titled: "월간 요약")
        if textSize == .largest {
            app.swipeUp()
            try check("summary categories", titled: "월간 요약")
        }

        app.navigationBars.buttons["예산"].tap()
        try check("budgets", titled: "카테고리 예산")
        open("식비")
        try check("budget form", titled: "식비 예산")
        app.navigationBars.buttons["취소"].tap()

        app.tabBars.buttons["구독"].tap()
        try check("subscriptions", titled: "구독 가계부")
        open("Music")
        try check("subscription form", titled: "구독 편집")
        if textSize == .standard {
            findMissingSubscriptionFields()
        }
        app.navigationBars.buttons["취소"].tap()

        app.tabBars.buttons["지출"].tap()
        try check("expenses", titled: "지출")
        open("택시")
        try check("expense form", titled: "지출 편집")
        app.navigationBars.buttons["취소"].tap()
        app.navigationBars.buttons["CSV 파일"].tap()
        app.buttons["CSV 가져오기"].tap()
        try check("import preview", titled: "지출 가져오기")
        app.navigationBars.buttons["취소"].tap()

        app.tabBars.buttons["월별"].tap()
        try check("payments", titled: "월별 고정 지출")
        app.buttons["캘린더"].tap()
        findBrokenDays()
        try check("calendar", titled: "월별 고정 지출")
        XCTAssertTrue(findings.isEmpty, "\n" + findings.joined(separator: "\n"))
    }

    private func open(_ name: String) {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        XCTAssertTrue(row.appears(within: 10), name)
        row.tap()
    }

    private func check(_ screen: String, titled title: String) throws {
        XCTAssertTrue(app.navigationBars[title].appears(within: 20), screen)
        let first = XCUIDevice.shared.appearance
        let second = first == .dark ? XCUIDevice.Appearance.light : .dark
        let pixels = try settledPixels(of: screen, in: first)
        try audit(screen)
        let texts = try visibleTexts()
        if texts.isEmpty {
            findings.append("\(screen): no text to check")
        }
        findBrokenLayout(screen, texts)
        findUnreadableText(screen, texts, in: first, pixels)
        XCUIDevice.shared.appearance = second
        findUnreadableText(screen, texts, in: second, try settledPixels(of: screen, in: second))
    }

    private func audit(_ screen: String) throws {
        var types: XCUIAccessibilityAuditType = [.hitRegion, .textClipped]
        if textSize == .standard {
            types.formUnion([.sufficientElementDescription, .trait, .elementDetection])
        }
        try app.performAccessibilityAudit(for: types) { issue in
            if issue.auditType == .textClipped, issue.element?.elementType == .searchField { return true }
            let element = issue.element.map { "'\($0.label)' \($0.frame)" } ?? "no element"
            self.findings.append("\(screen): \(issue.compactDescription) \(element)")
            return true
        }
    }

    private func visibleTexts() throws -> [XCUIElementSnapshot] {
        let root = try app.snapshot()
        var top = root.frame.minY, bottom = root.frame.maxY
        var texts: [XCUIElementSnapshot] = []

        func collect(_ element: XCUIElementSnapshot) -> Bool {
            switch element.elementType {
            case .navigationBar:
                top = max(top, element.frame.maxY)
                return false
            case .tabBar, .keyboard:
                bottom = min(bottom, element.frame.minY)
                return false
            case .searchField, .switch, .image, .statusBar:
                return false
            default:
                break
            }
            var hasText = false
            for child in element.children where collect(child) {
                hasText = true
            }
            let isText = Self.textTypes.contains(element.elementType)
                && !element.label.isEmpty
                && !element.label.contains("스크롤")
                && element.isEnabled
            if isText, !hasText {
                texts.append(element)
            }
            return hasText || isText
        }

        _ = collect(root)
        return texts.filter { $0.frame.minY >= top && $0.frame.maxY <= bottom }
    }

    private func findBrokenLayout(_ screen: String, _ texts: [XCUIElementSnapshot]) {
        let window = app.frame
        let singleLine = 64.0
        for text in texts {
            if text.frame.minX < window.minX - 1 || text.frame.maxX > window.maxX + 1 {
                findings.append("\(screen): '\(text.label)' is wider than the screen \(text.frame)")
            }
            let isSingleAmount = text.label.hasPrefix("₩") && !text.label.contains("+")
            if isSingleAmount, text.frame.height > singleLine * 1.5 {
                findings.append("\(screen): '\(text.label)' is broken into lines \(text.frame)")
            }
        }
    }

    private func findUnreadableText(
        _ screen: String,
        _ texts: [XCUIElementSnapshot],
        in appearance: XCUIDevice.Appearance,
        _ pixels: ScreenPixels?
    ) {
        let name = describe(appearance)
        guard let pixels else { return }
        for text in texts {
            let contrast = pixels.weakestTextContrast(in: text.frame)
            if contrast < 3 {
                let ratio = String(format: "%.2f", contrast)
                findings.append("\(screen): '\(text.label)' has contrast \(ratio) in \(name) \(text.frame)")
            }
        }
    }

    private func settledPixels(
        of screen: String,
        in appearance: XCUIDevice.Appearance
    ) throws -> ScreenPixels? {
        let edge = CGPoint(x: 2, y: app.frame.midY)
        let deadline = Date.now.addingTimeInterval(10)
        var previous: ScreenPixels?
        var states: [String] = []
        while Date.now < deadline {
            let screenshot = app.screenshot()
            let pixels = try XCTUnwrap(ScreenPixels(screenshot.image))
            let brightness = pixels.luminance(at: edge)
            let change = previous.map { pixels.changedShare(from: $0) } ?? 1
            let hasAppearance = appearance == .dark ? brightness < 0.1 : brightness > 0.7
            if hasAppearance, change < 0.001 {
                let attachment = XCTAttachment(screenshot: screenshot, quality: .medium)
                attachment.name = "\(screen) \(describe(appearance))"
                attachment.lifetime = .keepAlways
                add(attachment)
                return pixels
            }
            states.append(String(format: "%.3f/%.4f", brightness, change))
            previous = pixels
        }
        findings.append("\(screen): not settled, brightness/change \(states.suffix(3))")
        return nil
    }

    private func describe(_ appearance: XCUIDevice.Appearance) -> String {
        appearance == .dark ? "dark" : "light"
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
}
