import XCTest
@testable import SubscriptionBudget

final class ListOrderTests: XCTestCase {
    func testStoredOrdersKeepTheirNames() {
        XCTAssertEqual(ExpenseOrder(rawValue: "newest"), .newest)
        XCTAssertEqual(ExpenseOrder(rawValue: "daily"), .daily)
        XCTAssertEqual(ExpenseOrder(rawValue: "largest"), .largest)
        XCTAssertEqual(SubscriptionOrder(rawValue: "nextPayment"), .nextPayment)
        XCTAssertEqual(SubscriptionOrder(rawValue: "yearlyCost"), .yearlyCost)
    }
}
