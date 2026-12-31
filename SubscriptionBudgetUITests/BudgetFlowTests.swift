import XCTest

final class BudgetFlowTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["UITEST_STORE"] = "\(UUID().uuidString).store"
    }

    func testRecordsFlowIntoPlanBudgetAndSurviveRelaunch() {
        app.launch()
        addRecord(tab: "구독", nameField: "이름", name: "Music", amount: "10900")
        XCTAssertTrue(text(containing: "Music").appears(within: 10))
        capture("subscriptions")

        app.tabBars.buttons["월별"].tap()
        XCTAssertTrue(text(containing: "Music").appears(within: 10))
        XCTAssertTrue(text(containing: "오늘부터 낼 돈 1건").exists)
        XCTAssertTrue(app.staticTexts["오늘부터 낼 결제"].exists)
        XCTAssertFalse(app.staticTexts["이미 지난 결제"].exists)
        XCTAssertTrue(app.navigationBars.buttons["캘린더로 보내기"].exists)
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Music")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["구독 편집"].appears(within: 10))
        XCTAssertEqual(app.textFields["이름"].value as? String, "Music")
        app.navigationBars.buttons["취소"].tap()
        app.buttons["캘린더"].tap()
        let paymentDay = app.buttons.matching(NSPredicate(format: "value == %@", "결제 1건")).firstMatch
        XCTAssertTrue(paymentDay.appears(within: 10))
        capture("calendar")

        paymentDay.tap()
        let addOnDay = app.buttons["이 날에 지출 추가"]
        for _ in 0..<4 where !app.canTap(addOnDay) {
            app.swipeUp()
        }
        addOnDay.tap()
        enter("Lunch", into: "내용")
        enter("9000", into: "금액")
        app.navigationBars.buttons["저장"].tap()
        XCTAssertTrue(text(containing: "지출 1건, ₩9,000").appears(within: 10))
        capture("day in calendar")
        app.tabBars.buttons["지출"].tap()
        XCTAssertTrue(text(containing: "Lunch").appears(within: 10))
        capture("expenses")

        app.tabBars.buttons["요약"].tap()
        XCTAssertTrue(text(containing: "19,900").appears(within: 10))
        let spentToday = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "오늘 쓴 돈 1건")).firstMatch
        for _ in 0..<4 where !app.canTap(spentToday) {
            app.swipeUp()
        }
        spentToday.tap()
        XCTAssertTrue(app.navigationBars["오늘 쓴 돈"].appears(within: 10))
        XCTAssertTrue(text(containing: "Lunch").exists)
        capture("spent today")
        app.buttons["이전 날"].tap()
        XCTAssertTrue(app.navigationBars["하루 지출"].appears(within: 10))
        XCTAssertTrue(app.staticTexts["이 날에는 쓴 돈이 없어요"].exists)
        capture("spent the day before")
        app.buttons["오늘로"].tap()
        XCTAssertTrue(app.navigationBars["오늘 쓴 돈"].appears(within: 10))
        XCTAssertTrue(text(containing: "Lunch").appears(within: 10))
        app.navigationBars["오늘 쓴 돈"].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["월간 요약"].appears(within: 10))
        let spentThisWeek = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "이번 주 쓴 돈 1건")).firstMatch
        for _ in 0..<4 where !app.canTap(spentThisWeek) {
            app.swipeUp()
        }
        spentThisWeek.tap()
        XCTAssertTrue(app.navigationBars["한 주 지출"].appears(within: 10))
        XCTAssertTrue(text(containing: "Lunch").appears(within: 10))
        capture("spent this week")
        app.buttons["이전 주"].tap()
        XCTAssertTrue(app.staticTexts["이 주에는 쓴 돈이 없어요"].appears(within: 10))
        XCTAssertTrue(app.buttons["이번 주로"].exists)
        app.navigationBars["한 주 지출"].buttons["지출 추가"].tap()
        XCTAssertTrue(app.navigationBars["지출 추가"].appears(within: 10))
        XCTAssertTrue(app.buttons["오늘"].appears(within: 10))
        XCTAssertFalse(app.buttons["오늘"].isSelected)
        capture("expense added in the week before")
        app.navigationBars["지출 추가"].buttons["취소"].tap()
        XCTAssertTrue(app.navigationBars["지출 추가"].disappears(within: 10))
        app.navigationBars["한 주 지출"].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["월간 요약"].appears(within: 10))
        setBudget(category: "기타", amount: "15000")
        XCTAssertTrue(text(containing: "예산을 넘었어요: 기타 ₩4,900").appears(within: 10))
        capture("dashboard")

        app.tabBars.buttons["지출"].tap()
        let summaryTab = app.tabBars.buttons["요약"]
        XCTAssertTrue((summaryTab.value as? String)?.contains("1") ?? false, summaryTab.debugDescription)
        app.navigationBars.buttons["추가"].tap()
        app.buttons["₩1,000 더하기"].tap()
        XCTAssertEqual(app.textFields["금액"].value as? String, "1000")
        XCTAssertTrue(text(containing: "기타 예산을 ₩5,900 넘어요").appears(within: 10))
        capture("expense over budget")
        let share = app.buttons["내 몫 ₩500으로 바꾸기"]
        for _ in 0..<4 where !(share.exists && share.isHittable) {
            app.swipeUp()
        }
        share.tap()
        let undo = app.buttons["나누기 전 금액으로 되돌리기"]
        XCTAssertTrue(undo.appears(within: 10))
        XCTAssertFalse(share.exists)
        capture("split amount")
        undo.tap()
        XCTAssertTrue(share.appears(within: 10))
        app.navigationBars.buttons["취소"].tap()

        app.terminate()
        app.launch()
        XCTAssertTrue(text(containing: "예산을 넘었어요: 기타").appears(within: 20))
        app.tabBars.buttons["구독"].tap()
        XCTAssertTrue(text(containing: "Music").appears(within: 10))

        app.tabBars.buttons["지출"].tap()
        XCTAssertTrue(text(containing: "Lunch").appears(within: 10))
        XCTAssertFalse(text(containing: "찾은 지출").exists)
        app.searchFields.firstMatch.tap()
        app.searchFields.firstMatch.typeText("lun")
        XCTAssertTrue(text(containing: "찾은 지출 1건, ₩9,000").appears(within: 10))
        capture("search total")
    }

    func testLockHidesRecordsUntilTheOwnerIsChecked() {
        app.launchEnvironment["UITEST_SUBSCRIPTION_MONTHS_AGO"] = "3"
        app.launchEnvironment["UITEST_BACKUP"] = backup(of: "옛날 책", spentDaysAgo: 400)
        app.launch()
        XCTAssertTrue(text(containing: "7일 안의 결제").appears(within: 10))
        let total = text(containing: "전체, ₩10,900")
        XCTAssertTrue(total.exists)
        app.navigationBars.buttons["설정"].tap()
        app.buttons["요약에 보일 항목"].tap()
        let payments = app.switches["7일 안의 결제"]
        XCTAssertTrue(payments.appears(within: 10))
        payments.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let isHidden = expectation(for: NSPredicate(format: "value == %@", "0"), evaluatedWith: payments)
        wait(for: [isHidden], timeout: 10)
        capture("summary rows")
        app.navigationBars["요약 항목"].buttons.firstMatch.tap()
        for (mode, isDark) in [("어둡게", true), ("기기 설정대로", false), ("어둡게", true)] {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "화면 모드")).firstMatch.tap()
            let choice = app.buttons[mode].firstMatch
            XCTAssertTrue(choice.appears(within: 10))
            choice.tap()
            XCTAssertTrue(turns(dark: isDark), mode)
        }
        let toggle = app.switches["앱 잠금"]
        XCTAssertTrue(toggle.appears(within: 10))
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let isOn = expectation(for: NSPredicate(format: "value == %@", "1"), evaluatedWith: toggle)
        wait(for: [isOn], timeout: 10)
        XCTAssertFalse(app.buttons["잠금 해제"].exists)
        capture("settings")
        restoreBackup()

        app.terminate()
        app.launchEnvironment["UITEST_SUBSCRIPTION_MONTHS_AGO"] = nil
        app.launchEnvironment["UITEST_OWNER_CHECK_FAILS"] = "1"
        app.launch()
        XCTAssertTrue(app.buttons["잠금 해제"].appears(within: 20))
        XCTAssertFalse(total.exists)
        XCTAssertFalse(app.tabBars.buttons["지출"].exists)
        app.buttons["잠금 해제"].tap()
        XCTAssertTrue(app.staticTexts["가계부가 잠겨 있어요"].exists)
        XCTAssertTrue(turns(dark: true))
        capture("locked")

        app.terminate()
        app.launchEnvironment["UITEST_OWNER_CHECK_FAILS"] = nil
        app.launch()
        XCTAssertTrue(total.appears(within: 20), app.debugDescription)
        XCTAssertFalse(app.buttons["잠금 해제"].exists)
        XCTAssertFalse(text(containing: "7일 안의 결제").exists)
        XCTAssertTrue(turns(dark: true))
    }

    private func backup(of title: String, spentDaysAgo days: Double) -> String {
        let spentAt = Date.now.addingTimeInterval(-days * 86_400).timeIntervalSinceReferenceDate
        return """
        {"format":"subscription-budget-backup","version":1,"subscriptions":[],"settings":{},
        "expenses":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","title":"\(title)","amountMinorUnits":9000,
        "currencyCode":"KRW","spentAt":\(spentAt),"categoryCode":"other","note":""}],
        "budgets":[{"categoryCode":"transport","hasLimit":true,"limitMinorUnits":100000,
        "currencyCode":"KRW","pastLimits":[]}]}
        """
    }

    private func restoreBackup() {
        let choose = app.buttons["백업에서 되살리기"]
        for _ in 0..<5 where !app.canTap(choose) {
            app.swipeUp()
        }
        XCTAssertTrue(app.buttons["모든 기록 백업하기"].exists, app.debugDescription)
        choose.tap()
        let confirm = app.alerts.buttons["되살리기"]
        XCTAssertTrue(confirm.appears(within: 10), app.debugDescription)
        capture("backup to restore")
        confirm.tap()
        XCTAssertTrue(text(containing: "되살린 기록: 지출 1건, 예산 1개").appears(within: 10), app.debugDescription)
        choose.tap()
        XCTAssertTrue(text(containing: "백업에 있는 기록이 모두 앱에 있어요").appears(within: 10), app.debugDescription)
        capture("backup restored")
    }

    private func turns(dark isDark: Bool) -> Bool {
        let edge = CGPoint(x: 2, y: app.frame.midY)
        for _ in 0..<20 {
            if let pixels = ScreenPixels(app.screenshot().image), (pixels.luminance(at: edge) < 0.05) == isDark {
                return true
            }
            _ = app.staticTexts["-"].waitForExistence(timeout: 0.25)
        }
        return false
    }

    func testReceiptIsShownAndCanBeRemoved() {
        app.launchEnvironment["UITEST_RECEIPT"] = "1"
        app.launchEnvironment["UITEST_SUBSCRIPTION_MONTHS_AGO"] = "3"
        app.launchEnvironment["UITEST_SUBSCRIPTION_NOTE"] = "#가족"
        app.launch()
        app.tabBars.buttons["지출"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "장보기")).firstMatch
        XCTAssertTrue(row.appears(within: 10))
        XCTAssertTrue(row.label.contains("영수증 있음"), row.label)
        capture("expense with receipt")
        app.navigationBars.buttons["필터"].tap()
        app.buttons["영수증 있는 것만"].tap()
        XCTAssertTrue(text(containing: "찾은 지출 1건").appears(within: 10), app.debugDescription)
        capture("only expenses with receipts")
        let files = app.navigationBars.buttons["CSV 파일"]
        files.tap()
        XCTAssertTrue(app.buttons["영수증 사진 1장 보내기"].appears(within: 10), app.debugDescription)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
        XCTAssertTrue(app.buttons["영수증 사진 1장 보내기"].disappears(within: 10))
        row.tap()
        let photo = app.buttons["영수증 사진 크게 보기"]
        XCTAssertTrue(app.textFields["금액"].appears(within: 10))
        let tag = app.buttons["#가족"]
        for _ in 0..<4 where !app.canTap(tag) {
            app.swipeUp()
        }
        capture("recent tags")
        tag.tap()
        XCTAssertTrue(tag.disappears(within: 10), app.debugDescription)
        for _ in 0..<4 where !app.canTap(photo) {
            app.swipeUp()
        }
        photo.tap()
        XCTAssertTrue(app.navigationBars["영수증"].appears(within: 10))
        XCTAssertTrue(app.images["영수증 사진"].exists)
        XCTAssertTrue(app.buttons["사진 보내기"].exists)
        capture("receipt")
        app.buttons["닫기"].tap()
        XCTAssertTrue(app.navigationBars["영수증"].disappears(within: 10))
        let remove = app.buttons["사진 지우기"]
        for _ in 0..<4 where !app.canTap(remove) {
            app.swipeUp()
        }
        XCTAssertTrue(text(containing: "영수증 금액 ₩32,000과 같아요").appears(within: 30), app.debugDescription)
        capture("receipt total")
        remove.tap()
        XCTAssertTrue(app.buttons["영수증 사진 붙이기"].appears(within: 10), app.debugDescription)
        capture("receipt removed")
        app.navigationBars.buttons["저장"].tap()
        XCTAssertTrue(app.navigationBars["지출 편집"].disappears(within: 10))
        XCTAssertTrue(app.staticTexts["조건에 맞는 지출이 없어요"].appears(within: 10), app.debugDescription)
        app.buttons["조건 지우기"].tap()
        XCTAssertTrue(row.appears(within: 10))
        XCTAssertFalse(row.label.contains("영수증 있음"), row.label)
        XCTAssertTrue(row.label.contains("#가족"), row.label)
    }

    func testInvalidExpenseIsNotSavedAndValidOnesFollowEachOther() {
        app.launch()
        app.tabBars.buttons["지출"].tap()
        app.navigationBars.buttons["추가"].tap()
        app.navigationBars.buttons["저장"].tap()
        XCTAssertTrue(app.staticTexts["내용을 입력해 주세요"].appears(within: 10))
        pullDownExpenseForm()
        XCTAssertTrue(app.staticTexts["기록한 지출이 없어요"].appears(within: 10))
        app.navigationBars.buttons["추가"].tap()
        let category = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "분류")).firstMatch
        category.tap()
        app.buttons["식비"].tap()
        XCTAssertTrue(app.buttons["어제"].appears(within: 10))
        pullDownExpenseForm()
        XCTAssertFalse(app.navigationBars["지출 추가"].disappears(within: 2))
        app.buttons["어제"].tap()
        let yesterday = Date.now.addingTimeInterval(-86_400).formatted(
            .dateTime.month().day().locale(Locale(identifier: "ko_KR"))
        )
        for (title, amount) in [("Coffee", "4500"), ("cof", "3200")] {
            enter(title, into: "내용")
            if title != "Coffee" {
                let suggestion = app.buttons["Coffee"]
                XCTAssertTrue(suggestion.appears(within: 10))
                capture("suggested title")
                suggestion.tap()
                XCTAssertTrue(suggestion.disappears(within: 10))
                XCTAssertEqual(app.textFields["내용"].value as? String, "Coffee")
                let last = app.buttons["지난번 ₩4,500, \(yesterday)"]
                XCTAssertTrue(last.appears(within: 10))
                capture("last amount")
                last.tap()
                XCTAssertEqual(app.textFields["금액"].value as? String, "4500")
                XCTAssertFalse(last.exists)
                replaceAmount(with: amount)
            } else {
                enter(amount, into: "금액")
            }
            XCTAssertTrue(shown(category).contains("식비"), shown(category))
            let another = app.buttons["저장하고 하나 더 적기"]
            for _ in 0..<4 where !app.canTap(another) {
                app.swipeUp()
            }
            another.tap()
            XCTAssertTrue(
                text(containing: "'Coffee' 지출을 저장했어요").appears(within: 10),
                app.debugDescription
            )
            capture("saved \(amount)")
            let field = app.textFields["내용"]
            for _ in 0..<4 where !(field.exists && field.isHittable) {
                app.swipeDown()
            }
            XCTAssertTrue(shown(category).contains("기타"), shown(category))
        }
        app.navigationBars.buttons["취소"].tap()
        XCTAssertTrue(text(containing: "₩7,700").appears(within: 10))
        XCTAssertTrue(text(containing: "Coffee, 식비, \(yesterday)").exists)

        app.navigationBars.buttons["추가"].tap()
        enter("Laptop", into: "내용")
        enter("100000", into: "금액")
        let instalments = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "할부")).firstMatch
        for _ in 0..<4 where !app.canTap(instalments) {
            app.swipeUp()
        }
        instalments.tap()
        let threeMonths = app.buttons["3개월"]
        XCTAssertTrue(threeMonths.appears(within: 10), app.debugDescription)
        threeMonths.tap()
        XCTAssertTrue(
            text(containing: "첫 달에 ₩33,334, 다음 달부터 ₩33,333씩 적어요").appears(within: 10),
            app.debugDescription
        )
        capture("instalments")
        app.navigationBars.buttons["저장"].tap()
        XCTAssertTrue(text(containing: "Laptop 1/3").appears(within: 10), app.debugDescription)
        XCTAssertFalse(text(containing: "Laptop 2/3").exists)
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "다음 달부터 나갈 지출 2건")).firstMatch.tap()
        XCTAssertTrue(text(containing: "Laptop 3/3").appears(within: 10), app.debugDescription)
        capture("later instalments")
    }

    func testFrequentExpenseIsRecordedAgainInTwoTaps() {
        app.launchEnvironment["UITEST_SAMPLE_RECORDS"] = "1"
        app.launch()
        app.navigationBars.buttons["지출 추가"].tap()
        let lunch = app.buttons
            .matching(NSPredicate(format: "label BEGINSWITH %@", "점심, 식비, ₩85,000"))
            .firstMatch
        XCTAssertTrue(lunch.appears(within: 10))
        lunch.tap()
        XCTAssertTrue(text(containing: "식비 예산을 ₩70,000 넘어요").appears(within: 10))
        XCTAssertFalse(app.staticTexts["자주 쓰는 지출"].exists)
        app.navigationBars.buttons["저장"].tap()
        XCTAssertTrue(text(containing: "식비 ₩70,000").appears(within: 10))

        app.tabBars.buttons["지출"].tap()
        let taxis = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "택시"))
        XCTAssertTrue(taxis.firstMatch.appears(within: 10))
        taxis.firstMatch.swipeRight()
        app.buttons["다시 기록"].tap()
        XCTAssertTrue(app.navigationBars["지출 추가"].appears(within: 10))
        XCTAssertEqual(app.textFields["금액"].value as? String, "54000")
        XCTAssertTrue(text(containing: "같은 지출을 이미 기록했어요").appears(within: 10))
        capture("expense recorded again")
        app.navigationBars.buttons["저장"].tap()
        XCTAssertTrue(taxis.element(boundBy: 1).appears(within: 10))

        app.tabBars.buttons["요약"].tap()
        let year = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "년 요약")).firstMatch
        let repeated = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "택시 2번")).firstMatch
        let transport = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "교통, ")).firstMatch
        for row in [year, transport, repeated] {
            for _ in 0..<6 where !app.canTap(row) {
                app.swipeUp()
            }
            row.tap()
            if row == transport {
                let months = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "월, ₩108,000"))
                XCTAssertTrue(months.firstMatch.appears(within: 10))
                capture("year of one category")
                months.firstMatch.tap()
                XCTAssertTrue(app.navigationBars["교통"].appears(within: 10))
                app.navigationBars["교통"].buttons.firstMatch.tap()
                XCTAssertTrue(months.firstMatch.appears(within: 10))
                app.navigationBars.firstMatch.buttons.firstMatch.tap()
                XCTAssertTrue(app.navigationBars["1년 요약"].appears(within: 10))
            }
        }
        XCTAssertTrue(app.navigationBars["택시"].appears(within: 10))
        XCTAssertTrue(text(containing: "지출 2건, ₩108,000").appears(within: 10))
        XCTAssertTrue(text(containing: "한 번에 평균 ₩54,000").exists)
        capture("records of one title")
        app.buttons["오늘 다시 기록"].tap()
        XCTAssertTrue(app.navigationBars["지출 추가"].appears(within: 10))
        XCTAssertEqual(app.textFields["내용"].value as? String, "택시")
        XCTAssertEqual(app.textFields["금액"].value as? String, "54000")
        capture("same expense recorded today")
        app.navigationBars["지출 추가"].buttons["취소"].tap()
        XCTAssertTrue(app.navigationBars["지출 추가"].disappears(within: 10))
        app.navigationBars["택시"].buttons["이름 바꾸기"].tap()
        let newName = app.alerts.textFields.firstMatch
        XCTAssertTrue(newName.appears(within: 10))
        newName.tap()
        newName.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 2) + "Bus")
        XCTAssertTrue(newName.shows("Bus", within: 10), newName.debugDescription)
        capture("rename records")
        app.alerts.buttons["바꾸기"].tap()
        XCTAssertTrue(app.navigationBars["택시"].disappears(within: 10))
        XCTAssertTrue(text(containing: "Bus 2번").appears(within: 10))
        XCTAssertFalse(text(containing: "택시 2번").exists)
        capture("renamed records")
        let largest = app.buttons
            .matching(NSPredicate(format: "label BEGINSWITH %@", "점심, 식비, "))
            .firstMatch
        for _ in 0..<4 where !app.canTap(largest) {
            app.swipeUp()
        }
        capture("largest expenses of the year")
        largest.tap()
        XCTAssertTrue(app.navigationBars["지출 편집"].appears(within: 10))
        XCTAssertEqual(app.textFields["내용"].value as? String, "점심")
    }

    func testTotalBudgetWarnsInTheSummaryAndTheForm() {
        app.launchEnvironment["UITEST_SAMPLE_RECORDS"] = "1"
        app.launch()
        setBudget(category: "전체", amount: "1500000")
        XCTAssertTrue(text(containing: "한도에 가까워요: 전체 ₩87,100, 식비 ₩15,000 남음").appears(within: 10))
        capture("total budget")
        let rates = app.buttons["환율을 적고 원화로 합쳐 보기"]
        for _ in 0..<4 where !app.canTap(rates) {
            app.swipeUp()
        }
        rates.tap()
        enter("1000", into: "1 USD에 몇 원")
        capture("exchange rates")
        app.navigationBars["환율"].buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["원화로 합치면 약 ₩2,647,400"].appears(within: 10))
        app.navigationBars.buttons["예산"].tap()
        XCTAssertTrue(app.textFields["한 달 수입"].appears(within: 10))
        let unassigned = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", "₩1,300,000", "₩1,300,000")
        XCTAssertTrue(app.descendants(matching: .any).matching(unassigned).firstMatch.appears(within: 10))
        enter("4000000", into: "한 달 수입")
        enter("1500000", into: "한 달 저축 목표")
        capture("income")
        app.navigationBars["월 예산"].buttons.firstMatch.tap()
        XCTAssertTrue(text(containing: "수입에서 남은 돈").appears(within: 10))
        let left = NSPredicate(
            format: "label CONTAINS %@ OR value CONTAINS %@", "₩1,352,600 (33%)", "₩1,352,600 (33%)"
        )
        XCTAssertTrue(app.descendants(matching: .any).matching(left).firstMatch.exists)
        XCTAssertTrue(text(containing: "저축 목표까지 ₩147,400 모자라요").exists)
        let comparison = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "썼어요")).firstMatch
        for _ in 0..<4 where !app.canTap(comparison) {
            app.swipeUp()
        }
        comparison.tap()
        let today = Calendar.current.component(.day, from: .now)
        XCTAssertTrue(app.staticTexts["\(today)일까지 쓴 돈"].appears(within: 10))
        capture("day by day")
        if today > 1 {
            app.buttons["이전 날"].tap()
            XCTAssertTrue(app.staticTexts["\(today - 1)일까지 쓴 돈"].appears(within: 10))
            XCTAssertTrue(app.buttons["다음 날"].isEnabled)
            app.buttons["다음 날"].tap()
            XCTAssertTrue(app.staticTexts["\(today)일까지 쓴 돈"].appears(within: 10))
        }
        let food = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "식비, ₩215,000 덜 썼어요")).firstMatch
        for _ in 0..<4 where !app.canTap(food) {
            app.swipeUp()
        }
        XCTAssertTrue(food.exists, app.debugDescription)
        capture("changes by category")
        food.tap()
        XCTAssertTrue(app.navigationBars["식비"].appears(within: 10), app.debugDescription)
        XCTAssertTrue(text(containing: "보다 ₩215,000 덜 썼어요").appears(within: 10))
        app.navigationBars["식비"].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["날마다 비교"].appears(within: 10))
        app.navigationBars["날마다 비교"].buttons.firstMatch.tap()
        let share = app.buttons["이 달 요약 보내기"]
        for _ in 0..<4 where !share.exists {
            app.swipeUp()
        }
        XCTAssertTrue(share.exists)
        capture("send the summary")
        app.tabBars.buttons["구독"].tap()
        let incomeShare = NSPredicate(format: "label CONTAINS %@", "수입에서 차지하는 비율")
        XCTAssertTrue(app.descendants(matching: .any).matching(incomeShare).firstMatch.appears(within: 10))
        capture("share of the income")
        app.tabBars.buttons["지출"].tap()
        let dinner = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "US$1,234.50")).firstMatch
        XCTAssertTrue(dinner.appears(within: 10))
        for _ in 0..<4 where !app.canTap(dinner) {
            app.swipeUp()
        }
        dinner.tap()
        let won = app.buttons["원화 약 ₩1,234,500으로 바꾸기"]
        XCTAssertTrue(won.appears(within: 10), app.debugDescription)
        capture("foreign expense in won")
        won.tap()
        XCTAssertTrue(app.textFields["금액"].shows("1234500", within: 10))
        XCTAssertFalse(won.exists)
        app.navigationBars.buttons["취소"].tap()
        app.tabBars.buttons["요약"].tap()
        app.navigationBars.buttons["지출 추가"].tap()
        enter("90000", into: "금액")
        XCTAssertTrue(app.textFields["금액"].shows("90000", within: 10), app.textFields["금액"].debugDescription)
        XCTAssertTrue(text(containing: "전체 예산을 ₩2,900 넘어요").appears(within: 10))
        XCTAssertTrue(app.staticTexts["자주 쓰는 지출"].exists)
        capture("expense over total budget")
        app.navigationBars.buttons["취소"].tap()

        app.tabBars.buttons["구독"].tap()
        app.navigationBars.buttons["추가"].tap()
        enter("Cloud", into: "이름")
        enter("20", into: "금액")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "통화")).firstMatch.tap()
        XCTAssertTrue(app.buttons["USD"].appears(within: 10), app.debugDescription)
        app.buttons["USD"].tap()
        app.navigationBars.buttons["저장"].tap()
        XCTAssertTrue(
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "원화로 합치면 약")).firstMatch
                .appears(within: 10),
            app.debugDescription
        )
        let cloud = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Cloud")).firstMatch
        for _ in 0..<4 where !app.canTap(cloud) {
            app.swipeUp()
        }
        XCTAssertTrue(cloud.label.contains("약 ₩20,000"), cloud.label)
        capture("foreign subscription in won")
    }

    func testExpensesAreChangedTogetherAndListsAreOrdered() {
        app.launchEnvironment["UITEST_SAMPLE_RECORDS"] = "1"
        app.launch()
        app.tabBars.buttons["지출"].tap()
        let taxi = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "택시")).firstMatch
        let clinic = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "병원")).firstMatch
        XCTAssertTrue(taxi.appears(within: 10))
        app.navigationBars.buttons["선택"].tap()
        XCTAssertFalse(app.buttons["고른 지출 삭제"].isEnabled)
        taxi.tap()
        clinic.tap()
        XCTAssertTrue(app.staticTexts["2건 골랐어요"].appears(within: 10))
        XCTAssertTrue(app.staticTexts["₩66,000"].exists)
        XCTAssertTrue(taxi.isSelected)
        XCTAssertTrue(clinic.label.contains("감기약과 진료비"), clinic.label)
        capture("chosen expenses")
        app.buttons["분류 바꾸기"].tap()
        app.buttons["여가"].tap()
        XCTAssertTrue(app.staticTexts["2건 골랐어요"].disappears(within: 10))
        XCTAssertTrue(taxi.label.contains("여가"), taxi.label)
        XCTAssertTrue(clinic.label.contains("여가"), clinic.label)
        let moved = app.staticTexts["여가 분류로 2건을 옮겼어요"]
        XCTAssertTrue(moved.appears(within: 10))
        capture("moved expenses")
        app.buttons["되돌리기"].tap()
        XCTAssertTrue(moved.disappears(within: 10))
        XCTAssertTrue(taxi.label.contains("교통"), taxi.label)
        XCTAssertTrue(clinic.label.contains("건강"), clinic.label)

        app.navigationBars.buttons["선택"].tap()
        taxi.tap()
        clinic.tap()
        app.navigationBars.buttons["태그 붙이기"].tap()
        let newTag = app.buttons["새 태그"]
        XCTAssertTrue(newTag.appears(within: 10), app.debugDescription)
        newTag.tap()
        let tagName = app.alerts.textFields.firstMatch
        XCTAssertTrue(tagName.appears(within: 10))
        tagName.tap()
        tagName.typeText("trip")
        XCTAssertTrue(tagName.shows("trip", within: 10), tagName.debugDescription)
        app.alerts.buttons["붙이기"].tap()
        let attached = app.staticTexts["2건에 #trip 태그를 붙였어요"]
        XCTAssertTrue(attached.appears(within: 10), app.debugDescription)
        XCTAssertTrue(taxi.label.contains("#trip"), taxi.label)
        capture("tagged expenses")
        app.buttons["되돌리기"].tap()
        XCTAssertTrue(attached.disappears(within: 10))
        XCTAssertFalse(taxi.label.contains("#trip"), taxi.label)

        app.navigationBars.buttons["선택"].tap()
        taxi.tap()
        clinic.tap()
        app.buttons["고른 지출 삭제"].tap()
        XCTAssertTrue(app.staticTexts["지출 2건을 지웠어요"].appears(within: 10))
        XCTAssertFalse(taxi.exists)
        app.buttons["되돌리기"].tap()
        XCTAssertTrue(taxi.appears(within: 10))
        XCTAssertTrue(clinic.exists)
        orderLists()
    }

    private func orderLists() {
        let menu = app.navigationBars.buttons["필터"]
        XCTAssertTrue(menu.appears(within: 10))
        menu.tap()
        app.buttons["금액 큰 순"].tap()
        XCTAssertTrue(text(containing: "KRW 금액 큰 순").appears(within: 10))
        let amounts = ["₩1,200,000", "₩900,000", "₩600,000", "₩300,000", "₩85,000"].map {
            app.buttons.matching(NSPredicate(format: "label CONTAINS %@", $0)).firstMatch.frame.minY
        }
        XCTAssertEqual(amounts, amounts.sorted())
        XCTAssertEqual(Set(amounts).count, amounts.count)
        capture("expenses by amount")

        menu.tap()
        app.buttons["내용별 합계"].tap()
        XCTAssertTrue(text(containing: "점심 5건").appears(within: 10))
        capture("expenses by title")

        menu.tap()
        app.buttons["날짜별 합계"].tap()
        let today = Date.now.formatted(
            .dateTime.month().day().weekday(.wide).locale(Locale(identifier: "ko_KR"))
        )
        XCTAssertTrue(text(containing: today).appears(within: 10), today)
        XCTAssertTrue(text(containing: "₩151,000 + US$1,234.50").exists)
        capture("expenses by day")

        menu.tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "기간")).firstMatch.tap()
        app.buttons["지난달"].tap()
        XCTAssertTrue(text(containing: "찾은 지출 1건").appears(within: 10))
        XCTAssertTrue(text(containing: "₩300,000").exists)
        XCTAssertFalse(text(containing: "₩600,000").exists)
        capture("expenses of last month")
        app.navigationBars.buttons["CSV 파일"].tap()
        XCTAssertTrue(app.buttons["찾은 1건만 내보내기"].appears(within: 10))
        XCTAssertTrue(app.buttons["모두 내보내기"].exists)
        capture("export what was found")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
        XCTAssertTrue(app.buttons["모두 내보내기"].disappears(within: 10))
        menu.tap()
        app.buttons["조건 지우기"].tap()
        XCTAssertTrue(text(containing: "찾은 지출").disappears(within: 10))
        XCTAssertTrue(text(containing: today).exists)
        menu.tap()
        app.buttons["날짜로 찾기"].tap()
        XCTAssertTrue(app.navigationBars["기간 고르기"].appears(within: 10))
        capture("choose days")
        app.navigationBars.buttons["찾기"].tap()
        XCTAssertTrue(text(containing: "찾은 지출 4건").appears(within: 10))
        XCTAssertTrue(text(containing: "1일부터 ").exists)
        capture("expenses between days")
        menu.tap()
        app.buttons["조건 지우기"].tap()
        XCTAssertTrue(text(containing: "찾은 지출").disappears(within: 10))

        app.tabBars.buttons["구독"].tap()
        app.navigationBars.buttons["필터"].tap()
        app.buttons["비용 큰 순"].tap()
        XCTAssertTrue(text(containing: "1년 ₩14,808,000").appears(within: 10))
        let rows = ["클라우드", "Music", "Video"].map {
            app.buttons.matching(NSPredicate(format: "label CONTAINS %@", $0)).firstMatch.frame.minY
        }
        XCTAssertEqual(rows, rows.sorted())
        XCTAssertTrue(text(containing: "Music, 오늘, ").exists)
        XCTAssertFalse(text(containing: "Video, 오늘, ").exists)
        capture("subscriptions by cost")
        app.buttons["분류별로 보기"].tap()
        XCTAssertTrue(text(containing: "전체의 99%").appears(within: 10))
        XCTAssertTrue(text(containing: "전체의 1%").exists)
        capture("fixed costs by category")

        app.terminate()
        app.launchEnvironment["UITEST_SAMPLE_RECORDS"] = nil
        app.launch()
        app.tabBars.buttons["지출"].tap()
        XCTAssertTrue(text(containing: today).appears(within: 20), app.debugDescription)
        app.tabBars.buttons["구독"].tap()
        XCTAssertTrue(text(containing: "1년 ₩14,808,000").appears(within: 10), app.debugDescription)
    }

    func testCategoryOpensItsRecordsAndFollowsAnEdit() {
        app.launchEnvironment["UITEST_SAMPLE_RECORDS"] = "1"
        app.launch()
        let category = app.buttons
            .matching(NSPredicate(format: "label CONTAINS %@", "한도 ₩100,000, ₩15,000 남음"))
            .firstMatch
        for _ in 0..<6 where !app.canTap(category) {
            app.swipeUp()
        }
        category.tap()
        XCTAssertTrue(app.navigationBars["식비"].appears(within: 10))
        XCTAssertTrue(text(containing: "일 동안 하루 ₩").appears(within: 10))
        XCTAssertTrue(text(containing: "보다 ₩215,000 덜 썼어요").exists)
        XCTAssertFalse(text(containing: "택시").exists)
        let lunch = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "점심")).firstMatch
        XCTAssertEqual(app.buttons.matching(identifier: "chart-month").count, 6)
        capture("category trend")
        app.navigationBars["식비"].buttons["지출 추가"].tap()
        XCTAssertTrue(app.navigationBars["지출 추가"].appears(within: 10))
        let chosen = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "분류")).firstMatch
        XCTAssertTrue(chosen.appears(within: 10))
        XCTAssertTrue(shown(chosen).contains("식비"), shown(chosen))
        capture("expense added in a category")
        app.navigationBars["지출 추가"].buttons["취소"].tap()
        XCTAssertTrue(app.navigationBars["지출 추가"].disappears(within: 10))
        for _ in 0..<4 where !app.canTap(lunch) {
            app.swipeUp()
        }
        lunch.tap()
        replaceAmount(with: "120000")
        app.navigationBars.buttons["저장"].tap()
        XCTAssertTrue(app.navigationBars["식비"].appears(within: 10))
        for _ in 0..<3 where !text(containing: "한도 ₩100,000").exists {
            app.swipeDown()
        }
        XCTAssertTrue(text(containing: "한도 ₩100,000, ₩20,000 초과").appears(within: 10), app.debugDescription)
        XCTAssertFalse(text(containing: "일 동안 하루 ₩").exists)
        capture("category records")

        app.navigationBars["식비"].buttons.firstMatch.tap()
        let clinic = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "병원")).firstMatch
        let tabs = app.tabBars.firstMatch.frame.minY
        for _ in 0..<4 where !(clinic.exists && clinic.frame.maxY < tabs) {
            app.swipeUp()
        }
        XCTAssertTrue(app.staticTexts["가장 큰 지출"].exists)
        XCTAssertLessThan(lunch.frame.minY, clinic.frame.minY)
        XCTAssertTrue(lunch.label.contains("₩120,000"), lunch.label)
        capture("largest expenses")
        clinic.tap()
        XCTAssertTrue(app.navigationBars["지출 편집"].appears(within: 10))
        XCTAssertEqual(app.textFields["금액"].value as? String, "12000")
        app.buttons["환불받은 금액 빼기"].tap()
        let refund = app.alerts.textFields.firstMatch
        XCTAssertTrue(refund.appears(within: 10))
        refund.tap()
        refund.typeText("2000")
        XCTAssertTrue(refund.shows("2000", within: 10), refund.debugDescription)
        app.alerts.buttons["빼기"].tap()
        XCTAssertTrue(app.textFields["금액"].shows("10000", within: 10), app.debugDescription)
        capture("refund")
        app.navigationBars.buttons["취소"].tap()

        app.navigationBars.buttons["예산"].tap()
        let fill = app.buttons["쓴 돈에 맞춰 한도 정하기"]
        XCTAssertTrue(app.textFields["한 달 수입"].appears(within: 10))
        for _ in 0..<4 where !app.canTap(fill) {
            app.swipeUp()
        }
        fill.tap()
        XCTAssertTrue(app.buttons["정하기"].appears(within: 10))
        XCTAssertTrue(text(containing: "₩1,234,000").exists)
        XCTAssertTrue(text(containing: "₩28,000").exists)
        capture("limit suggestions")
        app.buttons["정하기"].tap()
        let other = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "기타")).firstMatch
        XCTAssertTrue(app.buttons["정하기"].disappears(within: 10))
        XCTAssertTrue(shown(other).contains("₩28,000"), shown(other))
        capture("filled limits")
    }

    func testYearSummaryOpensAMonth() {
        app.launchEnvironment["UITEST_SUBSCRIPTION_MONTHS_AGO"] = "24"
        app.launchEnvironment["UITEST_SUBSCRIPTION_NOTE"] = "netflix.com/cancel"
        app.launchEnvironment["UITEST_INCOME"] = "24000=100000"
        app.launch()
        let year = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "년 요약")).firstMatch
        for _ in 0..<4 where !app.canTap(year) {
            app.swipeUp()
        }
        year.tap()
        app.buttons["이전 해"].tap()
        XCTAssertTrue(app.buttons["올해로"].appears(within: 10))
        XCTAssertTrue(text(containing: "₩130,800").appears(within: 10))
        XCTAssertFalse(text(containing: "오늘까지 쓴 돈만").exists)
        XCTAssertTrue(app.buttons["1년 요약 보내기"].exists)
        XCTAssertTrue(app.buttons["달마다 나눈 표로 내보내기"].exists)
        XCTAssertTrue(text(containing: "한 달 평균 (12달)").exists)
        capture("year summary")
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "수입에서 모은 돈 (12달)")).firstMatch.tap()
        let savings = app.navigationBars["1년에 모은 돈"]
        XCTAssertTrue(savings.appears(within: 10), app.debugDescription)
        XCTAssertTrue(text(containing: "₩1,069,200 (89%)").appears(within: 10), app.debugDescription)
        capture("year savings")
        savings.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["1년 요약"].appears(within: 10))
        let january = app.buttons.matching(identifier: "year-month").firstMatch
        let middle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
        for _ in 0..<8 where !app.canTap(january) {
            middle.press(
                forDuration: 0.1,
                thenDragTo: middle.withOffset(CGVector(dx: 0, dy: -200)),
                withVelocity: .slow,
                thenHoldForDuration: 0.2
            )
        }
        january.tap()
        XCTAssertTrue(app.navigationBars["월간 요약"].appears(within: 10))
        for _ in 0..<4 where !app.buttons["이전 달"].exists {
            app.swipeDown()
        }
        XCTAssertTrue(text(containing: "년 1월").appears(within: 10))
        let back = app.buttons["이번 달로"]
        XCTAssertTrue(back.appears(within: 10))
        capture("way back to this month")
        back.tap()
        XCTAssertTrue(back.disappears(within: 10))
        XCTAssertTrue(text(containing: "7일 안의 결제").appears(within: 10))

        let threeMonthsAgo = Calendar.current.date(byAdding: .month, value: -3, to: .now) ?? .now
        app.buttons[monthTitle(of: .now)].firstMatch.tap()
        let earlier = app.buttons[monthTitle(of: threeMonthsAgo)].firstMatch
        XCTAssertTrue(earlier.appears(within: 10))
        capture("choose a month")
        earlier.tap()
        XCTAssertTrue(back.appears(within: 10))
        XCTAssertTrue(app.buttons[monthTitle(of: threeMonthsAgo)].firstMatch.exists)

        app.tabBars.buttons["구독"].tap()
        app.buttons["끊으면 아낄 돈 보기"].tap()
        let music = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Music, 1년 ₩130,800")).firstMatch
        XCTAssertTrue(music.appears(within: 10))
        music.tap()
        XCTAssertTrue(text(containing: "Music: netflix.com 열기").appears(within: 10), app.debugDescription)
        capture("cancel page")
        app.buttons["해지한 구독 1개를 중지로 바꾸기"].tap()
        let change = app.alerts.buttons["바꾸기"]
        XCTAssertTrue(change.appears(within: 10))
        change.tap()
        XCTAssertTrue(music.disappears(within: 10))
        app.navigationBars["아낄 돈 보기"].buttons.firstMatch.tap()
        XCTAssertTrue(text(containing: "중지됨").appears(within: 10))
    }

    func testSubscriptionCanBeEditedSearchedAndDeleted() {
        app.launch()
        addRecord(tab: "구독", nameField: "이름", name: "Music", amount: "10900")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Music")).firstMatch
        XCTAssertTrue(row.appears(within: 10))

        row.tap()
        replaceAmount(with: "12000")
        app.navigationBars.buttons["저장"].tap()
        XCTAssertTrue(text(containing: "12,000").appears(within: 10))

        row.swipeRight()
        app.buttons["중지"].tap()
        XCTAssertTrue(text(containing: "중지됨").appears(within: 10))
        XCTAssertTrue(app.staticTexts["₩0"].exists)
        capture("paused subscription")
        app.navigationBars.buttons["추가"].tap()
        enter("music", into: "이름")
        XCTAssertTrue(text(containing: "같은 이름의 구독을 중지해 뒀어요").appears(within: 10))
        capture("same subscription")
        enter("13500", into: "금액")
        let share = app.buttons["내 몫 ₩6,750으로 바꾸기"]
        for _ in 0..<6 where !app.canTap(share) {
            app.swipeUp()
        }
        share.tap()
        XCTAssertTrue(app.buttons["나누기 전 금액으로 되돌리기"].appears(within: 10))
        let message = app.buttons["나눠 낼 금액 알려 주기"]
        for _ in 0..<3 where !message.exists {
            app.swipeUp()
        }
        XCTAssertTrue(message.exists, app.debugDescription)
        capture("split subscription")
        let amount = app.textFields["금액"]
        for _ in 0..<6 where !amount.exists {
            app.swipeDown()
        }
        XCTAssertEqual(amount.value as? String, "6750")
        app.navigationBars.buttons["취소"].tap()
        row.swipeRight()
        app.buttons["다시 시작"].tap()
        XCTAssertTrue(text(containing: "중지됨").disappears(within: 10))
        XCTAssertFalse(app.staticTexts["₩0"].exists)

        app.buttons["끊으면 아낄 돈 보기"].tap()
        XCTAssertTrue(app.staticTexts["끊을까 하는 구독을 골라 보세요"].appears(within: 10))
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Music, 1년 ₩144,000")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["한 달에 ₩12,000 아껴요"].appears(within: 10))
        XCTAssertTrue(app.staticTexts["1년이면 ₩144,000 아껴요"].exists)
        capture("possible savings")
        app.navigationBars["아낄 돈 보기"].buttons.firstMatch.tap()
        XCTAssertTrue(row.appears(within: 10))
        XCTAssertFalse(text(containing: "중지됨").exists)

        app.tabBars.buttons["월별"].tap()
        XCTAssertTrue(text(containing: "오늘부터 낼 돈").appears(within: 10))
        XCTAssertFalse(text(containing: "매달 내지 않는 결제").exists)
        editSubscription {
            let cycle = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "주기")).firstMatch
            XCTAssertTrue(cycle.appears(within: 10))
            cycle.tap()
            let quarterly = app.buttons["3개월마다"].firstMatch
            XCTAssertTrue(quarterly.appears(within: 10))
            quarterly.tap()
        }
        app.tabBars.buttons["월별"].tap()
        XCTAssertTrue(text(containing: "매달 내지 않는 결제").appears(within: 10))
        XCTAssertTrue(text(containing: "일 뒤, 3개월마다").exists)
        capture("long billing cycles")
        let yearAhead = app.buttons["다음 12달 구독료 보기"]
        for _ in 0..<4 where !app.canTap(yearAhead) {
            app.swipeUp()
        }
        yearAhead.tap()
        XCTAssertTrue(app.staticTexts["₩48,000"].appears(within: 10))
        capture("year ahead")
        let quiet = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "결제 없음")).firstMatch
        XCTAssertTrue(quiet.exists)
        quiet.tap()
        XCTAssertTrue(app.staticTexts["예정된 결제가 없어요"].appears(within: 10))
        app.tabBars.buttons["구독"].tap()
        XCTAssertTrue(row.appears(within: 10))

        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.appears(within: 10))
        search.tap()
        search.typeText("zzz")
        XCTAssertTrue(app.staticTexts["조건에 맞는 구독이 없어요"].appears(within: 10))
        capture("nothing found")
        app.buttons["조건 지우기"].tap()
        XCTAssertTrue(row.appears(within: 10))
        XCTAssertFalse(text(containing: "찾은 구독").exists)
        search.tap()
        search.typeText("mus")
        XCTAssertTrue(text(containing: "찾은 구독 1개, 한 달 ₩4,000").appears(within: 10))
        capture("found subscriptions")
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3))
        XCTAssertTrue(text(containing: "찾은 구독").disappears(within: 10))

        askToDelete(row)
        app.alerts.buttons["취소"].tap()
        XCTAssertTrue(app.alerts.firstMatch.disappears(within: 10))
        XCTAssertTrue(row.appears(within: 10))

        askToDelete(row)
        app.alerts.buttons["삭제"].tap()
        XCTAssertTrue(app.staticTexts["등록된 구독이 없어요"].appears(within: 10))
        XCTAssertTrue(app.staticTexts["'Music' 구독을 지웠어요"].exists)
        capture("deleted subscription")
        app.buttons["되돌리기"].tap()
        XCTAssertTrue(text(containing: "12,000").appears(within: 10))
        XCTAssertTrue(row.exists)
        XCTAssertFalse(app.buttons["되돌리기"].exists)
    }

    func testImportShowsAPreviewAndSkipsExistingExpenses() {
        app.launchEnvironment["UITEST_REMINDERS_ALLOWED"] = "1"
        let days = (0..<3).compactMap { Calendar.current.date(byAdding: .month, value: -$0, to: .now) }
        let gym = days.map { day in
            let parts = Calendar.current.dateComponents([.year, .month, .day], from: day)
            let date = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
            return "\(date),Gym,health,50000,KRW,#gym,"
        }
        app.launchEnvironment["UITEST_IMPORT_CSV"] = """
        date,title,category,amount,currency,note,id
        \(gym.joined(separator: "\n"))
        2026-12-01,Lunch,food,9000,KRW,,6F9619FF-8B86-D011-B42D-00C04FC964FF
        2026-12-02,Book,productivity,12.50,USD,#gift,
        2026-02-30,Taxi,transport,5000,KRW,,
        """
        app.launch()
        app.tabBars.buttons["지출"].tap()
        chooseImport()
        XCTAssertTrue(text(containing: "날짜를 읽을 수 없어요: '2026-02-30'").appears(within: 10))
        capture("import preview")
        app.navigationBars.buttons["취소"].tap()
        XCTAssertTrue(app.staticTexts["기록한 지출이 없어요"].appears(within: 10))

        chooseImport()
        app.navigationBars.buttons["5건 추가"].tap()
        XCTAssertTrue(text(containing: "Lunch").appears(within: 10))
        XCTAssertTrue(text(containing: "Book").exists)

        text(containing: "Lunch").tap()
        replaceAmount(with: "9500")
        app.navigationBars.buttons["저장"].tap()
        XCTAssertTrue(text(containing: "9,500").appears(within: 10))
        chooseImport()
        XCTAssertTrue(text(containing: "금액: 앱 ₩9,500, 파일 ₩9,000").appears(within: 10))
        capture("edited expense")
        XCTAssertTrue(text(containing: "추가할 지출이 없어요").exists)
        XCTAssertFalse(app.navigationBars.buttons["0건 추가"].isEnabled)
        app.navigationBars.buttons["취소"].tap()

        let menu = app.navigationBars.buttons["필터"]
        XCTAssertTrue(menu.appears(within: 10))
        menu.tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "태그")).firstMatch.tap()
        app.buttons["#gift"].tap()
        XCTAssertTrue(text(containing: "#gift 찾은 지출 1건").appears(within: 10))
        XCTAssertFalse(text(containing: "Lunch").exists)
        capture("expenses with a tag")
        menu.tap()
        app.buttons["조건 지우기"].tap()
        XCTAssertTrue(text(containing: "Lunch").appears(within: 10))
        app.tabBars.buttons["요약"].tap()
        let year = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "년 요약")).firstMatch
        let weekdays = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "요일")).firstMatch
        let tag = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "#gym ")).firstMatch
        for row in [year, weekdays, tag] {
            for _ in 0..<6 where !app.canTap(row) {
                app.swipeUp()
            }
            row.tap()
            if row == weekdays {
                let page = app.navigationBars["요일마다 쓴 돈"]
                XCTAssertTrue(page.appears(within: 10), app.debugDescription)
                capture("spending by weekday")
                let today = Date.now.formatted(
                    Date.FormatStyle(locale: Locale(identifier: "ko_KR")).weekday(.wide)
                )
                let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(today) ")).firstMatch
                for _ in 0..<4 where !app.canTap(row) {
                    app.swipeUp()
                }
                row.tap()
                let records = app.navigationBars["\(today)에 쓴 돈"]
                XCTAssertTrue(records.appears(within: 10), app.debugDescription)
                XCTAssertTrue(text(containing: "Gym").exists)
                capture("records of one weekday")
                records.buttons.firstMatch.tap()
                XCTAssertTrue(page.appears(within: 10))
                page.buttons.firstMatch.tap()
                XCTAssertTrue(app.navigationBars["1년 요약"].appears(within: 10))
            }
        }
        XCTAssertTrue(app.navigationBars["#gym"].appears(within: 10))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Gym")).firstMatch.exists)
        XCTAssertTrue(app.buttons["나눠 낼 금액 알려 주기"].exists, app.debugDescription)
        XCTAssertTrue(text(containing: "2명이 나눠 내기").exists)
        capture("year of one tag")
        app.navigationBars["#gym"].buttons["지출 추가"].tap()
        enter("Shoes", into: "내용")
        enter("50000", into: "금액")
        app.navigationBars.buttons["저장"].tap()
        let shoes = text(containing: "Shoes")
        for _ in 0..<4 where !shoes.appears(within: 3) {
            app.swipeUp()
        }
        XCTAssertTrue(shoes.exists, app.debugDescription)
        capture("expense added with a tag")
        app.tabBars.buttons["지출"].tap()
        XCTAssertTrue(text(containing: "Lunch").appears(within: 10))

        app.searchFields.firstMatch.tap()
        app.searchFields.firstMatch.typeText("gym\n")
        XCTAssertTrue(text(containing: "찾은 지출 4건, ₩200,000").appears(within: 10))
        let average = app.staticTexts.matching(NSPredicate(
            format: "label BEGINSWITH %@ AND label ENDSWITH %@", "한 번에 평균 ₩50,000, 약 ", "일마다, 마지막은 오늘"
        ))
        XCTAssertTrue(average.firstMatch.exists, app.debugDescription)
        capture("average of what was found")

        app.tabBars.buttons["구독"].tap()
        let header = app.staticTexts["매달 쓰는 지출"]
        XCTAssertTrue(header.appears(within: 10))
        capture("monthly expense")
        app.buttons["Gym, ₩50,000"].tap()
        XCTAssertTrue(app.navigationBars["구독 추가"].appears(within: 10))
        XCTAssertEqual(app.textFields["이름"].value as? String, "Gym")
        XCTAssertEqual(app.textFields["금액"].value as? String, "50000")
        app.navigationBars.buttons["저장"].tap()
        XCTAssertTrue(header.disappears(within: 10))
        XCTAssertTrue(text(containing: "Gym").exists)

        app.navigationBars.buttons["추가"].tap()
        let trial = app.switches["무료 체험 중"]
        XCTAssertTrue(trial.appears(within: 10))
        trial.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertTrue(text(containing: "첫 결제일").appears(within: 10))
        XCTAssertFalse(text(containing: "시작일").exists)
        let reminder = app.buttons["첫 결제 알림 받기 (3일 전)"]
        for _ in 0..<3 where !app.canTap(reminder) {
            app.swipeUp()
        }
        reminder.tap()
        XCTAssertTrue(reminderPicker(showing: "3일 전").appears(within: 10))
        XCTAssertFalse(reminder.exists)
        capture("free trial")
        enter("Video", into: "이름")
        enter("17000", into: "금액")
        app.navigationBars.buttons["저장"].tap()
        let video = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Video")).firstMatch
        XCTAssertTrue(video.appears(within: 10))
        XCTAssertTrue(video.label.contains("첫 결제 전"), video.label)
    }

    private func chooseImport(titled title: String = "지출 가져오기") {
        let menu = app.navigationBars.buttons["CSV 파일"]
        XCTAssertTrue(menu.appears(within: 10))
        menu.tap()
        let button = app.buttons["CSV 가져오기"]
        XCTAssertTrue(button.appears(within: 10))
        button.tap()
        XCTAssertTrue(app.navigationBars[title].appears(within: 10))
    }

    func testReminderNeedsPermission() {
        app.launchEnvironment["UITEST_SUBSCRIPTION_MONTHS_AGO"] = "3"
        app.launchEnvironment["UITEST_SUBSCRIPTION_NOTE"] = "해지는 netflix.com/cancel에서"
        app.launch()
        editSubscription {
            chooseReminder("3일 전")
            XCTAssertTrue(text(containing: "알림이 꺼져 있어요").appears(within: 10))
            XCTAssertTrue(reminderPicker(showing: "끄기").appears(within: 10))
            let link = text(containing: "netflix.com 열기")
            for _ in 0..<4 where !app.canTap(link) {
                app.swipeUp()
            }
            XCTAssertTrue(link.exists, app.debugDescription)
            XCTAssertTrue(link.label.contains("/cancel"), link.label)
            capture("link in a note")
            let plan = app.buttons["1년 요금제와 비교하기"]
            for _ in 0..<4 where !app.canTap(plan) {
                app.swipeUp()
            }
            plan.tap()
            let comparison = app.navigationBars["1년 요금제 비교"]
            XCTAssertTrue(comparison.appears(within: 10), app.debugDescription)
            enter("109000", into: "1년 요금")
            XCTAssertTrue(app.staticTexts["1년에 ₩21,800 아껴요 (16%)"].appears(within: 10), app.debugDescription)
            XCTAssertTrue(app.staticTexts["10달 넘게 쓰면 1년 요금제가 더 싸요"].exists)
            capture("yearly plan")
            comparison.buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars["구독 편집"].appears(within: 10))
        }

        app.terminate()
        app.launchEnvironment["UITEST_REMINDERS_ALLOWED"] = "1"
        app.launchEnvironment["UITEST_OPENED_NOTIFICATION"] = "summary-monthly"
        app.launch()
        let lastMonth = Calendar.current.date(byAdding: .month, value: -1, to: .now) ?? .now
        XCTAssertTrue(app.buttons[monthTitle(of: lastMonth)].firstMatch.appears(within: 20), app.debugDescription)
        capture("opened last month")
        app.navigationBars.buttons["설정"].tap()
        let usualCurrency = app.buttons
            .matching(NSPredicate(format: "label BEGINSWITH %@", "새 지출의 통화"))
            .firstMatch
        XCTAssertTrue(usualCurrency.appears(within: 10), app.debugDescription)
        usualCurrency.tap()
        XCTAssertTrue(app.buttons["USD"].appears(within: 10), app.debugDescription)
        app.buttons["USD"].tap()
        let daily = app.switches["매일 지출 적기 알림"]
        XCTAssertTrue(daily.appears(within: 10))
        XCTAssertFalse(text(containing: "알림 시각").exists)
        daily.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertTrue(text(containing: "알림 시각").appears(within: 10))
        capture("daily reminder")
        let summary = app.switches["지난달 요약 알림"]
        for _ in 0..<4 where !app.canTap(summary) {
            app.swipeUp()
        }
        summary.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertTrue(summary.shows("1", within: 10), summary.debugDescription)
        capture("monthly reminder")
        let paymentTime = text(containing: "결제를 알릴 시각")
        for _ in 0..<4 where !paymentTime.exists {
            app.swipeUp()
        }
        XCTAssertTrue(paymentTime.exists, app.debugDescription)
        capture("payment reminder time")
        editSubscription {
            chooseReminder("3일 전")
            XCTAssertTrue(reminderPicker(showing: "3일 전").appears(within: 10))
            XCTAssertFalse(text(containing: "알림이 꺼져 있어요").exists)
        }
        editSubscription {
            XCTAssertTrue(reminderPicker(showing: "3일 전").appears(within: 10))
        }
        app.tabBars.buttons["지출"].tap()
        app.navigationBars.buttons["추가"].tap()
        let currency = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "통화")).firstMatch
        XCTAssertTrue(currency.appears(within: 10), app.debugDescription)
        XCTAssertTrue(shown(currency).contains("USD"), shown(currency))
        capture("usual currency")
    }

    private func reminderPicker(showing timing: String) -> XCUIElement {
        app.buttons.matching(
            NSPredicate(
                format: "label BEGINSWITH %@ AND (label CONTAINS %@ OR value CONTAINS %@)",
                "결제 알림", timing, timing
            )
        ).firstMatch
    }

    private func chooseReminder(_ timing: String) {
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "결제 알림")).firstMatch
        XCTAssertTrue(picker.appears(within: 10))
        picker.tap()
        let option = app.buttons[timing].firstMatch
        XCTAssertTrue(option.appears(within: 10))
        option.tap()
    }

    func testPausingFromDeletionKeepsPastMonthsAndImportStartsAfresh() {
        app.launchEnvironment["UITEST_IMPORT_SUBSCRIPTIONS_CSV"] = """
        name,category,amount,currency,cycle,started_at,next_renewal_at,active,note
        Magazine,entertainment,7000,KRW,monthly,2026-01-15,2027-01-15,true,가족과 함께 봐요 #가족
        """
        app.launchEnvironment["UITEST_SUBSCRIPTION_MONTHS_AGO"] = "3"
        app.launch()
        app.tabBars.buttons["구독"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Music")).firstMatch
        XCTAssertTrue(row.appears(within: 10))
        askToDelete(row)
        capture("delete warning")
        app.alerts.buttons["중지"].tap()
        XCTAssertTrue(text(containing: "중지됨").appears(within: 10))
        row.tap()
        XCTAssertTrue(text(containing: "마지막 이용일까지의 결제만 세요").appears(within: 10))
        capture("last day of a subscription")
        app.navigationBars.buttons["취소"].tap()
        XCTAssertTrue(row.appears(within: 10))

        app.tabBars.buttons["요약"].tap()
        XCTAssertTrue(app.buttons["이전 달"].appears(within: 10))
        app.buttons["이전 달"].tap()
        XCTAssertTrue(text(containing: "10,900").appears(within: 10))

        app.tabBars.buttons["구독"].tap()
        askToDelete(row)
        XCTAssertFalse(app.alerts.buttons["중지"].exists)
        app.alerts.buttons["삭제"].tap()
        XCTAssertTrue(app.staticTexts["등록된 구독이 없어요"].appears(within: 10))
        app.tabBars.buttons["요약"].tap()
        XCTAssertTrue(app.staticTexts["이 달에는 기록이 없어요"].appears(within: 10))

        app.tabBars.buttons["구독"].tap()
        chooseImport(titled: "구독 가져오기")
        XCTAssertTrue(text(containing: "되살릴 수 없어요: 중지한 날").appears(within: 10))
        app.navigationBars.buttons["1건 추가"].tap()
        let magazine = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Magazine")).firstMatch
        XCTAssertTrue(magazine.appears(within: 10))
        XCTAssertTrue(magazine.label.contains("가족과 함께 봐요"), magazine.label)
        capture("subscription note")
        let filter = app.navigationBars.buttons["필터"]
        filter.tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "태그")).firstMatch.tap()
        app.buttons["#가족"].tap()
        XCTAssertTrue(text(containing: "#가족 찾은 구독 1개").appears(within: 10))
        XCTAssertTrue(magazine.exists)
        capture("subscriptions with a tag")
        filter.tap()
        app.buttons["조건 지우기"].tap()
        XCTAssertTrue(text(containing: "찾은 구독").disappears(within: 10))
        magazine.tap()
        XCTAssertTrue(app.navigationBars["구독 편집"].appears(within: 10))
        let note = app.descendants(matching: .any)
            .matching(NSPredicate(format: "value == %@", "가족과 함께 봐요 #가족"))
            .firstMatch
        for _ in 0..<3 where !note.exists {
            app.swipeUp()
        }
        XCTAssertTrue(note.exists)
        capture("note in the form")
    }

    func testPriceChangeKeepsPastMonthsUnlessHistoryIsRewritten() {
        app.launchEnvironment["UITEST_SUBSCRIPTION_MONTHS_AGO"] = "3"
        app.launch()
        editSubscription {
            replaceAmount(with: "12000")
        }
        app.tabBars.buttons["요약"].tap()
        XCTAssertTrue(text(containing: "12,000").appears(within: 10))
        let year = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "년 요약")).firstMatch
        for _ in 0..<4 where !app.canTap(year) {
            app.swipeUp()
        }
        year.tap()
        XCTAssertTrue(app.navigationBars["1년 요약"].appears(within: 10))
        let rise = text(containing: "₩1,100 올랐어요")
        for _ in 0..<3 where !rise.exists {
            app.swipeUp()
        }
        XCTAssertTrue(rise.exists)
        capture("price rise")
        app.navigationBars["1년 요약"].buttons.firstMatch.tap()
        for _ in 0..<4 where !app.canTap(app.buttons["이전 달"]) {
            app.swipeDown()
        }
        app.buttons["이전 달"].tap()
        XCTAssertTrue(text(containing: "10,900").appears(within: 10))
        XCTAssertFalse(text(containing: "12,000").exists)
        capture("previous month")

        editSubscription {
            text(containing: "지난 결제 4번").tap()
            XCTAssertTrue(text(containing: "₩1,100 올랐어요").appears(within: 10))
            XCTAssertTrue(text(containing: "₩44,700").exists)
            capture("payment history")
            app.navigationBars["지난 결제"].buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars["구독 편집"].appears(within: 10))
            turnOnHistoryRewriting()
            capture("rewrite history")
        }
        app.tabBars.buttons["요약"].tap()
        XCTAssertTrue(text(containing: "12,000").appears(within: 10))
        XCTAssertFalse(text(containing: "10,900").exists)
    }

    func testLimitChangeKeepsPastWarningUnlessHistoryIsRewritten() {
        app.launchEnvironment["UITEST_SUBSCRIPTION_MONTHS_AGO"] = "3"
        app.launch()
        let warning = text(containing: "예산을 넘었어요: 기타")
        app.tabBars.buttons["요약"].tap()
        setBudget(category: "기타", amount: "5000", rewritingHistory: true)
        XCTAssertTrue(warning.appears(within: 10))

        setBudget(category: "기타", amount: "20000", replacing: 4)
        XCTAssertTrue(warning.disappears(within: 10))
        app.buttons["이전 달"].tap()
        XCTAssertTrue(warning.appears(within: 10))
        capture("previous month warning")

        setBudget(category: "기타", amount: "20000", replacing: 5, rewritingHistory: true)
        XCTAssertTrue(text(containing: "10,900").appears(within: 10))
        XCTAssertTrue(warning.disappears(within: 10))

        app.navigationBars.buttons["예산"].tap()
        let history = app.buttons["지난달까지 예산을 지켰는지 보기"]
        XCTAssertTrue(history.appears(within: 10))
        history.tap()
        XCTAssertTrue(app.navigationBars["지난 예산"].appears(within: 10))
        XCTAssertTrue(text(containing: "달을 지켰어요").appears(within: 10))
        let kept = NSPredicate(format: "label CONTAINS %@", "한도 ₩20,000, ₩9,100 남음")
        let month = app.buttons.matching(kept).firstMatch
        XCTAssertTrue(month.exists, app.debugDescription)
        capture("past budgets")
        for _ in 0..<4 where !app.canTap(month) {
            app.swipeUp()
        }
        month.tap()
        XCTAssertTrue(app.navigationBars["기타"].appears(within: 10), app.debugDescription)
        XCTAssertTrue(text(containing: "Music").appears(within: 10))
        capture("records behind a past budget")
    }

    private func askToDelete(_ row: XCUIElement) {
        row.swipeLeft()
        let delete = app.buttons["삭제"].firstMatch
        XCTAssertTrue(delete.appears(within: 10))
        delete.tap()
        let warning = app.alerts.staticTexts
            .matching(NSPredicate(format: "label CONTAINS %@", "지난 결제도 모든 달의 합계에서 사라져요"))
            .firstMatch
        XCTAssertTrue(warning.appears(within: 10))
    }

    private func editSubscription(_ change: () -> Void) {
        app.tabBars.buttons["구독"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Music")).firstMatch
        XCTAssertTrue(row.appears(within: 10))
        row.tap()
        change()
        app.navigationBars.buttons["저장"].tap()
        XCTAssertTrue(row.appears(within: 10))
    }

    private func monthTitle(of date: Date) -> String {
        date.formatted(Date.FormatStyle(locale: Locale(identifier: "ko_KR")).year().month())
    }

    private func shown(_ element: XCUIElement) -> String {
        "\(element.label) \(element.value as? String ?? "")"
    }

    private func replaceAmount(with value: String) {
        let amount = app.textFields["금액"]
        XCTAssertTrue(amount.appears(within: 10))
        amount.tap()
        amount.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + value)
        XCTAssertTrue(amount.shows(value, within: 10), amount.debugDescription)
    }

    private func addRecord(tab: String, nameField: String, name: String, amount: String) {
        app.tabBars.buttons[tab].tap()
        app.navigationBars.buttons["추가"].tap()
        enter(name, into: nameField)
        enter(amount, into: "금액")
        app.navigationBars.buttons["저장"].tap()
    }

    private func turnOnHistoryRewriting() {
        let toggle = app.switches["지난 기록도 바꾸기"]
        for _ in 0..<3 where !(toggle.exists && toggle.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(toggle.appears(within: 10))
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(toggle.value as? String, "1")
    }

    private func setBudget(
        category: String,
        amount: String,
        replacing length: Int = 0,
        rewritingHistory: Bool = false
    ) {
        app.navigationBars.buttons["예산"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", category)).firstMatch
        XCTAssertTrue(app.textFields["한 달 수입"].appears(within: 10))
        for _ in 0..<4 where !(row.appears(within: 2) && app.canTap(row)) {
            app.swipeUp()
        }
        row.tap()
        if rewritingHistory {
            turnOnHistoryRewriting()
        }
        let deletion = String(repeating: XCUIKeyboardKey.delete.rawValue, count: length)
        enter(deletion + amount, into: "월 한도")
        app.navigationBars.buttons["저장"].tap()
        let back = app.navigationBars["월 예산"].buttons.firstMatch
        XCTAssertTrue(back.appears(within: 10))
        back.tap()
    }

    private func pullDownExpenseForm() {
        let bar = app.navigationBars["지출 추가"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        bar.press(
            forDuration: 0.05,
            thenDragTo: bar.withOffset(CGVector(dx: 0, dy: 600)),
            withVelocity: .fast,
            thenHoldForDuration: 0
        )
    }

    private func enter(_ value: String, into field: String) {
        let element = app.textFields[field]
        XCTAssertTrue(element.appears(within: 10))
        element.tap()
        element.typeText(value)
    }

    private func text(containing value: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", value))
            .firstMatch
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
