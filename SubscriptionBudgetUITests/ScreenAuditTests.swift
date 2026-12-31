import XCTest

final class ScreenAuditTests: XCTestCase {
    private enum TextSize {
        case standard
        case largest
    }

    private struct VisibleText: CustomStringConvertible {
        let label: String
        let frame: CGRect
        let visibleFrame: CGRect

        var isCutAtTheTop: Bool {
            !visibleFrame.isEmpty && visibleFrame.minY > frame.minY
        }

        var description: String {
            "\(label.prefix(20)) \(Int(frame.minY))-\(Int(frame.maxY)), seen \(Int(visibleFrame.height))"
        }
    }

    private struct MovedAudit {
        let screen: String
        let texts: [VisibleText]
        let isUnnamed: Bool
    }

    private struct NotSettled: Error {
        let screen: String
        let state: String
    }

    private static let smallestVisibleHeight = 100.0
    private static let textTypes: Set<XCUIElement.ElementType> = [.staticText, .button, .other, .cell]

    private var app: XCUIApplication!
    private var isDark = false
    private var textSize = TextSize.standard
    private var findings: [String] = []
    private var cleanSizes: [String: [CGSize]] = [:]
    private var movedAudits: [MovedAudit] = []

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["UITEST_STORE"] = "\(UUID().uuidString).store"
        app.launchEnvironment["UITEST_SAMPLE_RECORDS"] = "1"
        app.launchEnvironment["UITEST_IMPORT_CSV"] = """
        date,title,category,amount,currency,note,id
        2026-12-01,친구들과 함께 간 주말 저녁 식사,food,1234000,KRW,,
        2026-12-02,병원,health,1234000,KRW,,6F9619FF-8B86-D011-B42D-00C04FC964FF
        2026-02-30,택시,transport,5000,KRW,,
        """
        app.launchEnvironment["UITEST_IMPORT_SUBSCRIPTIONS_CSV"] = """
        name,category,amount,currency,cycle,started_at,next_renewal_at,active
        친구들과 함께 보는 영화,entertainment,1234000,KRW,yearly,2026-01-31,2027-01-31,true
        예전 잡지,entertainment,7000,KRW,monthly,2025-01-15,2026-06-15,false
        뉴스,entertainment,7000,KRW,weekly,2026-01-15,2027-01-15,true
        """
    }

    func testEveryScreenInLightModeWithStandardText() throws {
        try checkEveryScreen()
    }

    func testEveryScreenInDarkModeWithLargestText() throws {
        isDark = true
        textSize = .largest
        app.launchEnvironment["UITEST_DARK_MODE"] = "1"
        app.launchArguments += [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ]
        try checkEveryScreen()
    }

    private func checkEveryScreen() throws {
        app.launch()
        try check("summary", titled: "월간 요약")
        scroll(to: element(containing: "Music, 오늘, "))
        let comparison = element(containing: "보다 ₩149,000 덜 썼어요")
        bringIntoView(comparison)
        comparison.tap()
        try check("month pace", titled: "날마다 비교")
        app.navigationBars["날마다 비교"].buttons.firstMatch.tap()
        let week = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "이번 주 쓴 돈")).firstMatch
        bringIntoView(week, lookingUpFirst: true)
        week.tap()
        try check("week", titled: "한 주 지출")
        app.navigationBars["한 주 지출"].buttons.firstMatch.tap()
        chooseChartMonth()
        try check("summary chart", titled: "월간 요약")
        let year = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "년 요약")).firstMatch
        bringIntoView(year)
        year.tap()
        try check("year summary", titled: "1년 요약")
        app.navigationBars["1년 요약"].buttons.firstMatch.tap()
        openCategory(withLimit: "한도 ₩100,000")
        try check("category records", titled: "식비")
        app.navigationBars["식비"].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["월간 요약"].appears(within: 10))
        reopen()
        bringIntoView(element(containing: "감기약과 진료비"))
        dragTowardsTheEnd()
        moveCutLineOffTheTop()
        try check("summary end", titled: "월간 요약")

        app.navigationBars.buttons["설정"].tap()
        try check("settings", titled: "설정")
        let summaryRows = app.buttons["요약에 보일 항목"]
        bringIntoView(summaryRows)
        summaryRows.tap()
        try check("summary rows", titled: "요약 항목")
        app.navigationBars["요약 항목"].buttons.firstMatch.tap()
        app.navigationBars["설정"].buttons.firstMatch.tap()
        app.navigationBars.buttons["예산"].tap()
        try check("budgets", titled: "월 예산")
        let pastBudgets = app.buttons["지난달까지 예산을 지켰는지 보기"]
        bringIntoView(pastBudgets)
        pastBudgets.tap()
        try check("past budgets", titled: "지난 예산")
        app.navigationBars["지난 예산"].buttons.firstMatch.tap()
        let suggestions = app.buttons["쓴 돈에 맞춰 한도 정하기"]
        bringIntoView(suggestions)
        suggestions.tap()
        try check("limit suggestions", titled: "한도 정하기")
        app.navigationBars.buttons["취소"].tap()
        bringIntoView(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "식비")).firstMatch)
        open("식비")
        try check("budget form", titled: "식비 예산")
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "₩600,000")).firstMatch.tap()
        XCTAssertEqual(app.textFields["월 한도"].value as? String, "600000")
        app.navigationBars.buttons["취소"].tap()

        app.tabBars.buttons["구독"].tap()
        try check("subscriptions", titled: "구독 가계부")
        let savings = app.buttons["끊으면 아낄 돈 보기"]
        bringIntoView(savings)
        savings.tap()
        let choice = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "1년 ")).firstMatch
        XCTAssertTrue(choice.appears(within: 10))
        choice.tap()
        try check("possible savings", titled: "아낄 돈 보기")
        app.navigationBars["아낄 돈 보기"].buttons.firstMatch.tap()
        open("Music")
        try check("subscription form", titled: "구독 편집")
        if textSize == .standard {
            findMissingSubscriptionFields()
        }
        let history = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "지난 결제 4번")).firstMatch
        bringIntoView(history)
        history.tap()
        try check("payment history", titled: "지난 결제")
        app.navigationBars["지난 결제"].buttons.firstMatch.tap()
        app.navigationBars.buttons["취소"].tap()
        app.navigationBars.buttons["CSV 파일"].tap()
        app.buttons["CSV 가져오기"].tap()
        try check("subscription import preview", titled: "구독 가져오기")
        app.navigationBars.buttons["취소"].tap()

        app.tabBars.buttons["지출"].tap()
        try check("expenses", titled: "지출")
        try chooseAndLeave("택시")
        app.navigationBars.buttons["추가"].tap()
        XCTAssertTrue(element(containing: "점심, 식비, ₩85,000").appears(within: 10))
        try check("new expense form", titled: "지출 추가")
        app.navigationBars.buttons["취소"].tap()
        try deleteAndRestore("택시")
        open("택시")
        try check("expense form", titled: "지출 편집")
        app.navigationBars.buttons["취소"].tap()
        app.navigationBars.buttons["CSV 파일"].tap()
        app.buttons["CSV 가져오기"].tap()
        try check("import preview", titled: "지출 가져오기")
        app.navigationBars.buttons["취소"].tap()

        app.tabBars.buttons["월별"].tap()
        try check("payments", titled: "월별 고정 지출")
        let yearAhead = app.buttons["다음 12달 구독료 보기"]
        bringIntoView(yearAhead)
        yearAhead.tap()
        try check("year ahead", titled: "앞으로 낼 구독료")
        app.navigationBars["앞으로 낼 구독료"].buttons.firstMatch.tap()
        bringIntoView(app.buttons["캘린더"])
        app.buttons["캘린더"].tap()
        findBrokenDays()
        try check("calendar", titled: "월별 고정 지출")
        openDayWithExpenses()
        try check("calendar day", titled: "월별 고정 지출")
        compareMovedTextsWithCleanScreens()
        XCTAssertTrue(findings.isEmpty, "\n" + findings.joined(separator: "\n"))
    }

    private func reopen() {
        app.terminate()
        app.launchEnvironment["UITEST_SAMPLE_RECORDS"] = nil
        app.launch()
        XCTAssertTrue(app.navigationBars["월간 요약"].appears(within: 20), app.debugDescription)
    }

    private func openCategory(withLimit limit: String) {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", limit)).firstMatch
        bringIntoView(row)
        tapRow(row)
    }

    private func openDayWithExpenses() {
        let today = app.buttons
            .matching(NSPredicate(format: "value == %@", "결제 3건, 지출 ₩151,000 + US$1,234.50"))
            .firstMatch
        bringIntoView(today)
        today.tap()
        scroll(to: element(containing: "지출 4건, ₩151,000 + US$1,234.50"))
    }

    private func deleteAndRestore(_ name: String) throws {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        XCTAssertTrue(row.appears(within: 10))
        move(row, above: app.tabBars.firstMatch.frame.minY)
        let frame = row.frame
        row.swipeLeft()
        let delete = app.buttons["삭제"].firstMatch
        XCTAssertTrue(delete.appears(within: 10), "\(name) \(frame) in \(app.frame)")
        delete.tap()
        let undo = app.buttons["되돌리기"]
        XCTAssertTrue(undo.appears(within: 10))
        XCTAssertFalse(row.exists)
        try check("deleted expense", titled: "지출")
        undo.tap()
        XCTAssertTrue(row.appears(within: 10))
        XCTAssertFalse(undo.exists)
    }

    private func move(_ row: XCUIElement, above limit: CGFloat) {
        guard row.frame.midY > limit - 40 else { return }
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        let end = start.withOffset(CGVector(dx: 0, dy: limit - 80 - row.frame.midY))
        start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
    }

    private func chooseAndLeave(_ name: String) throws {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        XCTAssertTrue(row.appears(within: 10), name)
        if textSize == .largest {
            findMovedList("at the top", row) {}
            move(row, above: app.frame.midY)
            findMovedList("in the middle", row) { choose(row) }
        }
        app.navigationBars.buttons["선택"].tap()
        choose(row)
        try check("chosen expenses", titled: "지출")
        if textSize == .largest {
            chooseTheLast("₩1,200,000")
        }
        app.navigationBars.buttons["완료"].tap()
        XCTAssertTrue(app.navigationBars.buttons["선택"].appears(within: 10))
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
        for _ in 0..<14 {
            if row.exists, row.isHittable { return }
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0.1)
        }
        XCTFail("\(name) is not on the screen")
    }

    private func chooseTheLast(_ amount: String) {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", amount)).firstMatch
        let bar = app.descendants(matching: .any)["selection-bar"].firstMatch
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        for _ in 0..<14 {
            if row.exists, row.frame.maxY <= bar.frame.minY { break }
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0.1)
        }
        XCTAssertLessThanOrEqual(row.frame.maxY, bar.frame.minY, "\(row.frame) \(barFrames)")
        row.tap()
        XCTAssertTrue(app.staticTexts["2건 골랐어요"].appears(within: 10), "\(row.frame) \(barFrames)")
        XCTAssertTrue(row.isSelected)
    }

    private func choose(_ row: XCUIElement) {
        row.tap()
        XCTAssertTrue(app.staticTexts["1건 골랐어요"].appears(within: 10), "\(row.frame) \(barFrames)")
        XCTAssertTrue(row.isSelected)
    }

    private func findMovedList(_ place: String, _ row: XCUIElement, whileChoosing act: () -> Void) {
        let before = "\(row.frame) \(barFrames)"
        let top = row.frame.minY
        app.navigationBars.buttons["선택"].tap()
        XCTAssertTrue(app.navigationBars.buttons["완료"].appears(within: 10))
        let offered = "\(row.frame) \(barFrames)"
        act()
        app.navigationBars.buttons["완료"].tap()
        XCTAssertTrue(app.navigationBars.buttons["선택"].appears(within: 10))
        if abs(row.frame.minY - top) > 1 {
            findings.append("list moved \(place): \(before), \(offered), \(row.frame) \(barFrames)")
        }
    }

    private var barFrames: String {
        let selection = app.descendants(matching: .any)["selection-bar"].firstMatch
        let bottom = selection.exists ? "\(selection.frame)" : "none"
        return "navigation \(app.navigationBars.firstMatch.frame), selection \(bottom)"
    }

    private func chooseChartMonth() {
        let months = app.buttons.matching(identifier: "chart-month")
        scroll(to: months.firstMatch)
        let month = months.element(boundBy: 3)
        XCTAssertEqual(months.count, 6)
        XCTAssertTrue((month.value as? String)?.contains("지출 ₩600,000, 구독 ₩") ?? false, month.debugDescription)
        month.tap()
        XCTAssertTrue(month.isSelected)
    }

    private func scroll(to element: XCUIElement) {
        bringIntoView(element)
        moveCutLineOffTheTop()
    }

    private func bringIntoView(_ element: XCUIElement, lookingUpFirst: Bool = false) {
        let lower = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
        let upper = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
        let ways = [(lower, top), (upper, lower)]
        for (start, end) in lookingUpFirst ? ways.reversed() : ways {
            var previous: [String]?
            for _ in 0..<14 {
                if app.canTap(element) { return }
                if element.exists, element.isHittable, app.isUnderTheTitle(element) {
                    upper.press(
                        forDuration: 0.1,
                        thenDragTo: upper.withOffset(CGVector(dx: 0, dy: 200)),
                        withVelocity: .slow,
                        thenHoldForDuration: 0.2
                    )
                    if app.canTap(element) { return }
                }
                let current = try? allTexts().map(\.description)
                if let current, current == previous { break }
                previous = current
                start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0.1)
            }
        }
        let visible = (try? allTexts().map(\.description).joined(separator: "; ")) ?? ""
        XCTFail("\(element) is not on the screen: \(visible)")
    }

    private func dragTowardsTheEnd() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).press(
            forDuration: 0.05,
            thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)),
            withVelocity: .fast,
            thenHoldForDuration: 0.1
        )
    }

    private func moveCutLineOffTheTop() {
        for _ in 0..<5 {
            guard let line = (try? allTexts())?.first(where: \.isCutAtTheTop) else { return }
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            let distance = line.frame.height - line.visibleFrame.height + 20
            start.press(
                forDuration: 0.1,
                thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance)),
                withVelocity: .slow,
                thenHoldForDuration: 0.2
            )
        }
    }

    private func open(_ name: String) {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        if !row.waitForExistence(timeout: 2) || !app.canTap(row) {
            bringIntoView(row)
        }
        tapRow(row)
    }

    private func tapRow(_ row: XCUIElement) {
        print("tapping \(row.label) at \(row.frame) in \(app.frame)")
        row.tap()
    }

    private func check(_ screen: String, titled title: String) throws {
        XCTAssertTrue(app.navigationBars[title].appears(within: 20), "\(screen): \(app.debugDescription)")
        let pixels = try settledPixels(of: screen)
        let texts = try visibleTexts()
        try audit(screen, showing: texts)
        if texts.isEmpty {
            findings.append("\(screen): no text to check")
        }
        findBrokenLayout(screen, texts)
        findUnreadableText(screen, texts, pixels)
    }

    private func audit(_ screen: String, showing texts: [VisibleText]) throws {
        let types: XCUIAccessibilityAuditType = switch textSize {
        case .standard: [.hitRegion, .sufficientElementDescription, .trait, .elementDetection]
        case .largest: .textClipped
        }
        var before = texts
        for _ in 0..<3 {
            let cut = try cutTexts()
            var unnamed: [String] = []
            try performAudit(of: screen, for: types) { issue in
                if issue.auditType == .textClipped, issue.element?.elementType == .searchField { return true }
                if let element = issue.element {
                    self.findings.append("\(screen): \(issue.compactDescription) '\(element.label)' \(element.frame)")
                } else {
                    print("\(screen) has an issue without an element: \(issue.debugDescription), cut: \(cut)")
                    unnamed.append("\(screen): \(issue.compactDescription) no element among \(before), cut: \(cut)")
                }
                return true
            }
            let after = try visibleTexts()
            let hasMoved = after.map(\.frame) != before.map(\.frame)
            if hasMoved {
                print("\(screen) moved during the audit, \(unnamed.count) without an element: \(before) -> \(after), cut: \(cut)")
            }
            if unnamed.isEmpty {
                remember(texts, on: screen, hasMoved: hasMoved)
                return
            }
            guard hasMoved else {
                findings += unnamed
                return
            }
            try bringBack(before)
            let returned = try visibleTexts()
            let missing = Set(before.map(\.label)).subtracting(returned.map(\.label))
            guard missing.isEmpty else {
                findings += unnamed + ["\(screen): \(missing) did not come back"]
                return
            }
            before = returned
        }
        movedAudits.append(MovedAudit(screen: screen, texts: texts, isUnnamed: true))
    }

    private func remember(_ texts: [VisibleText], on screen: String, hasMoved: Bool) {
        if hasMoved {
            movedAudits.append(MovedAudit(screen: screen, texts: texts, isUnnamed: false))
        }
        if screen != "summary end" {
            for text in texts {
                cleanSizes[text.label, default: []].append(text.frame.size)
            }
        }
    }

    private func compareMovedTextsWithCleanScreens() {
        for audit in movedAudits where audit.isUnnamed || audit.screen == "summary end" {
            let unproven = audit.texts.filter { text in
                !(cleanSizes[text.label] ?? []).contains {
                    abs($0.width - text.frame.width) <= 1 && abs($0.height - text.frame.height) <= 1
                }
            }
            let sizes = unproven.map { "\($0.label) \($0.frame.size), clean \(cleanSizes[$0.label] ?? [])" }
            print("\(audit.screen) has \(audit.texts.count) texts, not as large as on a clean screen: \(sizes)")
            if audit.isUnnamed, !unproven.isEmpty || audit.texts.isEmpty {
                findings.append("\(audit.screen): moved during every audit, unproven \(sizes)")
            }
        }
    }

    private func performAudit(
        of screen: String,
        for types: XCUIAccessibilityAuditType,
        handling issue: @escaping (XCUIAccessibilityAuditIssue) throws -> Bool
    ) throws {
        do {
            try app.performAccessibilityAudit(for: types, issue)
        } catch let error as NSError where Self.isTimeout(error) {
            print("\(screen) audit timed out, trying once more: \(error)")
            try app.performAccessibilityAudit(for: types, issue)
        }
    }

    private static func isTimeout(_ error: NSError) -> Bool {
        error.domain == "com.apple.xcode.xctest.accessibilityAudit" && error.code == -56
    }

    private func bringBack(_ texts: [VisibleText]) throws {
        guard let anchor = texts.max(by: { $0.label.count < $1.label.count }) else { return }
        bringIntoView(element(containing: anchor.label))
        for _ in 0..<4 {
            guard let text = try allTexts().first(where: { $0.label == anchor.label }) else { return }
            let distance = anchor.frame.minY - text.frame.minY
            if abs(distance) <= 2 { return }
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            start.press(
                forDuration: 0.1,
                thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance + (distance > 0 ? 10 : -10))),
                withVelocity: .slow,
                thenHoldForDuration: 0.2
            )
        }
    }

    private func visibleTexts() throws -> [VisibleText] {
        try allTexts().filter {
            !$0.visibleFrame.isEmpty
                && $0.visibleFrame.height >= min($0.frame.height, Self.smallestVisibleHeight)
        }
    }

    private func cutTexts() throws -> [VisibleText] {
        try allTexts().filter { $0.visibleFrame.height < $0.frame.height }
    }

    private func allTexts() throws -> [VisibleText] {
        let root = try app.snapshot()
        var top = root.frame.minY, bottom = root.frame.maxY
        var texts: [XCUIElementSnapshot] = [], barTexts: [XCUIElementSnapshot] = []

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
                if element.identifier == "chart-month" { return false }
                if ["undo-bar", "selection-bar"].contains(element.identifier) {
                    bottom = min(bottom, element.frame.minY)
                    barTexts = element.children.flatMap(\.labelled)
                    return false
                }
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
        let window = root.frame
        let content = CGRect(x: window.minX, y: top, width: window.width, height: bottom - top)
        return texts.map {
            VisibleText(label: $0.label, frame: $0.frame, visibleFrame: $0.frame.intersection(content))
        } + barTexts.map {
            VisibleText(label: $0.label, frame: $0.frame, visibleFrame: $0.frame)
        }
    }

    private func findBrokenLayout(_ screen: String, _ texts: [VisibleText]) {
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
        _ texts: [VisibleText],
        _ pixels: ScreenPixels
    ) {
        for text in texts {
            let contrast = pixels.weakestTextContrast(in: text.visibleFrame)
            if contrast < 3 {
                let ratio = String(format: "%.2f", contrast)
                findings.append("\(screen): '\(text.label)' has contrast \(ratio) \(text.frame)")
                findings.append(pixels.sketch(of: text.visibleFrame))
            }
        }
    }

    private func settledPixels(of screen: String) throws -> ScreenPixels {
        let edge = CGPoint(x: 2, y: app.frame.midY)
        let deadline = Date.now.addingTimeInterval(10)
        var previous: ScreenPixels?
        var state = ""
        while Date.now < deadline {
            let screenshot = app.screenshot()
            let pixels = try XCTUnwrap(ScreenPixels(screenshot.image))
            let brightness = pixels.luminance(at: edge)
            let change = previous.map { pixels.changedShare(from: $0) } ?? 1
            let hasAppearance = isDark ? brightness < 0.1 : brightness > 0.7
            if hasAppearance, change < 0.001 {
                let attachment = XCTAttachment(screenshot: screenshot, quality: .medium)
                attachment.name = screen
                attachment.lifetime = .keepAlways
                add(attachment)
                return pixels
            }
            state = String(format: "brightness %.3f, change %.4f", brightness, change)
            previous = pixels
        }
        throw NotSettled(screen: screen, state: state)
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
        for label in ["통화", "분류", "주기", "시작일", "다음 결제일", "사용 중", "1년 비용: ₩130,800", "지난 결제 4번"]
        where !element(containing: label).exists {
            findings.append("subscription form: '\(label)' has no element")
        }
        for label in ["결제 알림", "지난 기록도 바꾸기", "이번 달부터 적용하고 지난달까지는 그대로 둬요"] {
            for _ in 0..<3 where !element(containing: label).exists {
                app.swipeUp()
            }
            if !element(containing: label).appears(within: 10) {
                findings.append("subscription form: '\(label)' has no element after scrolling")
            }
        }
    }

    private func element(containing label: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", label))
            .firstMatch
    }
}

private extension XCUIElementSnapshot {
    var labelled: [XCUIElementSnapshot] {
        let nested = children.flatMap(\.labelled)
        return nested.isEmpty && !label.isEmpty ? [self] : nested
    }
}
