import XCTest
@testable import SubscriptionBudget

final class DayShadesTests: XCTestCase {
    func testDaysAreShadedByTheirShareOfTheLargestDay() {
        XCTAssertEqual(
            DayShades.shades(of: [1: [won(90_000)], 2: [won(60_000)], 3: [won(30_000)], 4: [won(1)], 5: [won(60_001)]]),
            [1: 3, 2: 2, 3: 1, 4: 1, 5: 3]
        )
    }

    func testEachCurrencyIsComparedWithItself() {
        XCTAssertEqual(
            DayShades.shades(of: [
                1: [won(90_000)],
                2: [won(9_000), Money(minorUnits: 5_000, currency: .usd)],
                3: [Money(minorUnits: 1_000, currency: .usd)]
            ]),
            [1: 3, 2: 3, 3: 1]
        )
    }

    func testNothingIsShadedWithoutDaysToCompare() {
        XCTAssertEqual(DayShades.shades(of: [:]), [:])
        XCTAssertEqual(DayShades.shades(of: [1: [won(90_000)]]), [:])
        XCTAssertEqual(DayShades.shades(of: [1: [won(90_000)], 2: [won(0)], 3: []]), [:])
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }
}
