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

    func testAcceptedAmountsNeverOverflowTotals() {
        let texts = ["9223372036854775807", "5000000000000000000", "1000000000000", "12000"]
        for currency in Currency.allCases {
            let accepted = texts.compactMap {
                AmountParser.parse($0, currency: currency, locale: korean)
            }
            XCTAssertFalse(accepted.isEmpty)
            let repeated = Array(repeating: accepted, count: 1_000).flatMap { $0 }
            XCTAssertNoThrow(try SpendingCalculator.totalsByCurrency(of: repeated), currency.rawValue)
            let charges = repeated.map { RecurringCharge(money: $0, cycle: .monthly) }
            XCTAssertNoThrow(
                try SpendingCalculator.monthlyFixedTotalsByCurrency(of: charges), currency.rawValue
            )
        }
    }

    func testMisplacedGroupingIsNotReadAsALargerAmount() {
        for text in ["12,50", "1,5", "1,2345", "1.2,3", ",500", "1,,000", "1,000,"] {
            XCTAssertNil(AmountParser.parse(text, currency: .usd, locale: korean), text)
        }
    }

    func testRegularGroupingIsAccepted() {
        XCTAssertEqual(
            AmountParser.parse("1,234,567", currency: .krw, locale: korean)?.minorUnits, 1_234_567
        )
        XCTAssertEqual(
            AmountParser.parse(
                "12,34,567.50", currency: .usd, locale: Locale(identifier: "en_IN")
            )?.minorUnits,
            123_456_750
        )
    }

    func testEditableTextRoundTripsInEveryDigitStyle() {
        let money = Money(minorUnits: 1_234_550, currency: .eur)
        for identifier in ["ko_KR", "de_CH", "fr_FR", "ar_EG", "fa_IR", "hi_IN"] {
            let locale = Locale(identifier: identifier)
            let text = AmountParser.editableText(for: money, locale: locale)
            XCTAssertEqual(
                AmountParser.parse(text, currency: .eur, locale: locale), money, "\(identifier) \(text)"
            )
        }
    }

    func testFullWidthDigitsAreRead() {
        XCTAssertEqual(
            AmountParser.parse("１２,０００", currency: .krw, locale: korean),
            Money(minorUnits: 12_000, currency: .krw)
        )
        XCTAssertNil(AmountParser.parse("천", currency: .krw, locale: korean))
        XCTAssertNil(AmountParser.parse("1²", currency: .krw, locale: korean))
    }
}
