import UIKit
import XCTest
@testable import SubscriptionBudget

final class CategoryIconTests: XCTestCase {
    func testEveryCategoryHasItsOwnSymbol() {
        let names = SpendingCategory.allCases.map(\.symbolName)
        XCTAssertEqual(Set(names).count, names.count)
        for name in names {
            XCTAssertNotNil(UIImage(systemName: name), name)
        }
    }
}
