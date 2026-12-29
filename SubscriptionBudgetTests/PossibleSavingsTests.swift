import XCTest
@testable import SubscriptionBudget

final class PossibleSavingsTests: XCTestCase {
    func testNothingIsSavedUntilOneIsChosen() throws {
        XCTAssertNil(try PossibleSavings(charges: []))
    }

    func testMonthsAndYearsAreCountedForEveryCycleAndCurrency() throws {
        let savings = try XCTUnwrap(
            PossibleSavings(charges: [
                RecurringCharge(money: Money(minorUnits: 10_900, currency: .krw), cycle: .monthly),
                RecurringCharge(money: Money(minorUnits: 120_000, currency: .krw), cycle: .yearly),
                RecurringCharge(money: Money(minorUnits: 799, currency: .usd), cycle: .monthly)
            ])
        )
        XCTAssertEqual(
            savings.monthly,
            [Money(minorUnits: 20_900, currency: .krw), Money(minorUnits: 799, currency: .usd)]
        )
        XCTAssertEqual(
            savings.yearly,
            [Money(minorUnits: 250_800, currency: .krw), Money(minorUnits: 9_588, currency: .usd)]
        )
    }

    func testTooLargeAmountsAreReported() {
        let charge = RecurringCharge(money: Money(minorUnits: .max, currency: .krw), cycle: .monthly)
        XCTAssertThrowsError(try PossibleSavings(charges: [charge]))
    }
}
