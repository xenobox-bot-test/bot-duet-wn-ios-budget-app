import XCTest
@testable import SubscriptionBudget

final class AmountParserTests: XCTestCase {
    private let korean = Locale(identifier: "ko_KR")
    private let german = Locale(identifier: "de_DE")

    func testParsesGroupedWholeAmount() {
        XCTAssertEqual(
            AmountParser.parse(" 14,900 ", currency: .krw, locale: korean),
            Money(minorUnits: 14_900, currency: .krw)
        )
    }

    func testPadsMissingFractionDigits() {
        XCTAssertEqual(
            AmountParser.parse("12.5", currency: .usd, locale: korean),
            Money(minorUnits: 1_250, currency: .usd)
        )
    }

    func testUsesLocaleSeparators() {
        XCTAssertEqual(
            AmountParser.parse("1.234,56", currency: .eur, locale: german),
            Money(minorUnits: 123_456, currency: .eur)
        )
    }

    func testRejectsInvalidAmounts() {
        for text in ["", "abc", "12abc", "-5", "1.2.3", "5.", "9.999", "99999999999999999999"] {
            XCTAssertNil(AmountParser.parse(text, currency: .usd, locale: korean), text)
        }
        XCTAssertNil(AmountParser.parse("10.5", currency: .krw, locale: korean))
    }

    func testEditableTextRoundTrips() {
        for (money, locale) in [
            (Money(minorUnits: 1_234_567, currency: .krw), korean),
            (Money(minorUnits: 123_450, currency: .eur), german)
        ] {
            let text = AmountParser.editableText(for: money, locale: locale)
            XCTAssertEqual(AmountParser.parse(text, currency: money.currency, locale: locale), money)
        }
    }
}
