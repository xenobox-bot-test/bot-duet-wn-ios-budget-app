import XCTest
@testable import SubscriptionBudget

final class RareAmountTests: XCTestCase {
    private let korean = Locale(identifier: "ko_KR")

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
}
