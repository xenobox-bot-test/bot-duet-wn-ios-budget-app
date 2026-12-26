import XCTest
@testable import SubscriptionBudget

final class AmountStepTests: XCTestCase {
    private let korean = Locale(identifier: "ko_KR")
    private let german = Locale(identifier: "de_DE")

    func testStepsAddUpFromAnEmptyField() {
        let step = Money(minorUnits: 10_000, currency: .krw)
        XCTAssertEqual(AmountStep.adding(step, to: " ", locale: korean), "10000")
        XCTAssertEqual(AmountStep.adding(step, to: "14,900", locale: korean), "24900")
        let cents = Money(minorUnits: 500, currency: .eur)
        XCTAssertEqual(AmountStep.adding(cents, to: "1,5", locale: german), "6,50")
    }

    func testTextThatIsNoAmountIsLeftAlone() {
        let step = Money(minorUnits: 1_000, currency: .krw)
        for text in ["abc", "10.5", "-5", String(AmountParser.largestMinorUnits)] {
            XCTAssertNil(AmountStep.adding(step, to: text, locale: korean), text)
        }
    }

    func testLargeTextOffersOneSmallAndOneLargeStep() {
        XCTAssertEqual(AmountStep.mainSteps(in: .krw).map(\.minorUnits), [1_000, 10_000])
        XCTAssertEqual(AmountStep.mainSteps(in: .usd).map(\.minorUnits), [100, 1_000])
    }

    func testEveryStepCanBeReadBack() {
        for currency in Currency.allCases {
            for step in AmountStep.steps(in: currency) {
                let text = AmountStep.adding(step, to: "", locale: german) ?? ""
                XCTAssertEqual(AmountParser.parse(text, currency: currency, locale: german), step)
            }
        }
    }
}
