import UIKit
import UserNotifications
import XCTest
@testable import SubscriptionBudget

@MainActor
final class QuickActionsTests: XCTestCase {
    func testEveryOfferedItemIsUnderstoodOnce() {
        for item in QuickActions.items {
            let actions = QuickActions()
            XCTAssertTrue(actions.request(item))
            XCTAssertEqual(actions.takeRequest()?.rawValue, item.type)
            XCTAssertNil(actions.takeRequest())
        }
        XCTAssertEqual(QuickActions.items.map(\.localizedTitle), ["지출 추가"])
    }

    func testOpenFormIsNotReplaced() throws {
        let actions = QuickActions()
        let item = try XCTUnwrap(QuickActions.items.first)
        XCTAssertFalse(actions.request(item, whilePresenting: true))
        XCTAssertNil(actions.requested)
    }

    func testRunningAppOpensOneExpenseForm() async throws {
        XCTAssertEqual(UIApplication.shared.shortcutItems?.map(\.localizedTitle), ["지출 추가"])
        let scene = try XCTUnwrap(
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        )
        let delegate = try XCTUnwrap(scene.delegate as? UIWindowSceneDelegate)
        let root = try XCTUnwrap(scene.windows.compactMap(\.rootViewController).first)
        let item = try XCTUnwrap(QuickActions.items.first)
        var answers: [Bool] = []

        delegate.windowScene?(scene, performActionFor: item) { answers.append($0) }
        for _ in 0..<100 where root.presentedViewController == nil {
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertNotNil(root.presentedViewController)
        delegate.windowScene?(scene, performActionFor: item) { answers.append($0) }

        XCTAssertEqual(answers, [true, false])
        XCTAssertNil(QuickActions.shared.requested)
        root.dismiss(animated: false)
    }

    func testRepeatingRemindersOpenTheirScreens() {
        XCTAssertTrue(UNUserNotificationCenter.current().delegate is AppDelegate)
        let actions = QuickActions()
        XCTAssertFalse(actions.request(openedNotification: "\(PaymentReminder.identifierPrefix)a-24"))
        XCTAssertNil(actions.requested)
        XCTAssertFalse(actions.request(openedNotification: DailyReminder.identifier, whilePresenting: true))
        XCTAssertNil(actions.requested)
        XCTAssertTrue(actions.request(openedNotification: DailyReminder.identifier))
        XCTAssertEqual(actions.takeRequest(), .addExpense)
        XCTAssertTrue(actions.request(openedNotification: MonthlyReminder.identifier))
        XCTAssertEqual(actions.takeRequest(), .lastMonthSummary)
    }

    func testTheWidgetLinkOpensAnExpenseForm() throws {
        let actions = QuickActions()
        let link = try XCTUnwrap(WidgetLink.addExpense)
        XCTAssertFalse(actions.request(opened: link, whilePresenting: true))
        XCTAssertNil(actions.requested)
        XCTAssertFalse(actions.request(opened: link.appending(path: "other")))
        XCTAssertNil(actions.requested)
        XCTAssertTrue(actions.request(opened: link))
        XCTAssertEqual(actions.takeRequest(), .addExpense)
    }

    func testUnknownItemIsIgnored() {
        let actions = QuickActions()
        XCTAssertFalse(actions.request(UIApplicationShortcutItem(type: "old", localizedTitle: "예전 동작")))
        XCTAssertNil(actions.requested)
    }
}
