import UIKit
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

    func testUnknownItemIsIgnored() {
        let actions = QuickActions()
        XCTAssertFalse(actions.request(UIApplicationShortcutItem(type: "old", localizedTitle: "예전 동작")))
        XCTAssertNil(actions.requested)
    }
}
