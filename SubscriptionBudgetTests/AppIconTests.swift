import UIKit
import XCTest

final class AppIconTests: XCTestCase {
    func testAppHasAnIcon() throws {
        let icons = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])
        let primary = try XCTUnwrap(icons["CFBundlePrimaryIcon"] as? [String: Any])
        XCTAssertEqual(primary["CFBundleIconName"] as? String, "AppIcon")
        let file = try XCTUnwrap((primary["CFBundleIconFiles"] as? [String])?.last)
        XCTAssertNotNil(UIImage(named: file))
    }
}
