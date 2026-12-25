import XCTest
@testable import SubscriptionBudget

final class MoneyTests: XCTestCase {
    func testAmountUsesCurrencyFractionDigits() {
        XCTAssertEqual(Money(minorUnits: 14_900, currency: .krw).amount, Decimal(14_900))
        XCTAssertEqual(Money(minorUnits: 1_299, currency: .usd).amount, Decimal(string: "12.99"))
        XCTAssertEqual(Money(minorUnits: 980, currency: .jpy).amount, Decimal(980))
    }

    func testDecimalAmountRoundsHalfAwayFromZero() throws {
        let half = try XCTUnwrap(Decimal(string: "12.345"))
        XCTAssertEqual(try Money(amount: half, currency: .usd).minorUnits, 1_235)
        XCTAssertEqual(try Money(amount: -half, currency: .usd).minorUnits, -1_235)
        XCTAssertEqual(try Money(amount: half, currency: .krw).minorUnits, 12)
    }

    func testDecimalAmountOutsideIntegerRangeThrows() {
        let huge = Decimal(Int.max) * 10
        XCTAssertThrowsError(try Money(amount: huge, currency: .krw)) { error in
            XCTAssertEqual(error as? MoneyError, .amountOutOfRange)
        }
    }

    func testAddingSameCurrency() throws {
        let sum = try Money(minorUnits: 10, currency: .usd)
            .adding(Money(minorUnits: 20, currency: .usd))
        XCTAssertEqual(sum, Money(minorUnits: 30, currency: .usd))
    }

    func testAddingDifferentCurrenciesThrows() {
        XCTAssertThrowsError(try Money.zero(.usd).adding(.zero(.krw))) { error in
            XCTAssertEqual(error as? MoneyError, .currencyMismatch(.usd, .krw))
        }
    }

    func testAddingOverflowThrows() {
        let largest = Money(minorUnits: .max, currency: .krw)
        XCTAssertThrowsError(try largest.adding(Money(minorUnits: 1, currency: .krw))) { error in
            XCTAssertEqual(error as? MoneyError, .amountOutOfRange)
        }
    }
}
