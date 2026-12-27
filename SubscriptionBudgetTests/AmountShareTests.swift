import XCTest
@testable import SubscriptionBudget

final class AmountShareTests: XCTestCase {
    private let korean = Locale(identifier: "ko_KR")

    func testShareIsRoundedUpSoThatNothingIsMissing() {
        XCTAssertEqual(share(of: "12,000", among: 2), 6_000)
        XCTAssertEqual(share(of: "10000", among: 3), 3_334)
        XCTAssertEqual(share(of: "1", among: 20), 1)
        XCTAssertEqual(share(of: "10.01", among: 2, .usd), 501)
        for people in AmountShare.people {
            let paid = (share(of: "9999", among: people) ?? 0) * people
            XCTAssertGreaterThanOrEqual(paid, 9_999)
            XCTAssertLessThan(paid, 9_999 + people)
        }
    }

    func testOnlyARealAmountCanBeShared() {
        for text in ["", "0", "abc", "-5", "10.5"] {
            XCTAssertNil(share(of: text, among: 2), text)
        }
        XCTAssertNil(share(of: "1000", among: 1))
        XCTAssertNotNil(share(of: String(AmountParser.largestMinorUnits), among: 20))
    }

    private func share(of text: String, among people: Int, _ currency: Currency = .krw) -> Int? {
        AmountShare.share(of: text, among: people, currency: currency, locale: korean)?.minorUnits
    }
}
