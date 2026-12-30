import XCTest
@testable import SubscriptionBudget

final class AppearanceTests: XCTestCase {
    func testOnlyAChoiceOverridesTheDevice() {
        XCTAssertNil(Appearance.system.colorScheme)
        XCTAssertEqual(Appearance.light.colorScheme, .light)
        XCTAssertEqual(Appearance.dark.colorScheme, .dark)
    }

    func testStoredNamesStayTheSame() {
        XCTAssertEqual(Appearance.allCases.map(\.rawValue), ["system", "light", "dark"])
        XCTAssertEqual(Set(Appearance.allCases.map(\.displayName)).count, 3)
    }
}
