import XCTest
@testable import SubscriptionBudget

final class RareAmountTests: XCTestCase {
    private let korean = Locale(identifier: "ko_KR")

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

    func testCentsKeepTheirPlace() {
        for (text, units) in [("0.05", 5), ("0.5", 50), ("0.50", 50), ("10", 1_000)] {
            let money = AmountParser.parse(text, currency: .eur, locale: korean)
            XCTAssertEqual(money?.minorUnits, units, text)
        }
        XCTAssertEqual(
            AmountParser.editableText(for: Money(minorUnits: 5, currency: .usd), locale: korean), "0.05"
        )
        XCTAssertNil(AmountParser.parse("0.5", currency: .jpy, locale: korean))
        XCTAssertFalse(Money(minorUnits: 1_234, currency: .jpy).formatted(locale: korean).contains("."))
        XCTAssertTrue(Money(minorUnits: 1_234, currency: .usd).formatted(locale: korean).contains("12.34"))
    }

    func testZeroAndNegativeAmountsAreRejected() {
        for text in ["0", "0.00", "-1", "\u{2212}5", "(5)"] {
            var expense = ExpenseDraft(today: .now)
            expense.title = "Lunch"
            expense.currency = .usd
            expense.amountText = text
            XCTAssertThrowsError(try expense.validated(locale: korean), text)
        }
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
}
