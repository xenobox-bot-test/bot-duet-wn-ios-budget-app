import XCTest
@testable import SubscriptionBudget

final class ExchangeRatesTests: XCTestCase {
    func testConvertsThroughBaseCurrency() throws {
        let rates = try ExchangeRates(base: .krw, ratesToBase: [.usd: 1_400, .jpy: 10])
        XCTAssertEqual(try rates.convert(2, from: .usd, to: .krw), 2_800)
        XCTAssertEqual(try rates.convert(2_800, from: .krw, to: .usd), 2)
        XCTAssertEqual(try rates.convert(1, from: .usd, to: .jpy), 140)
    }

    func testSameCurrencyNeedsNoRate() throws {
        let rates = try ExchangeRates(base: .krw)
        XCTAssertEqual(try rates.convert(5, from: .eur, to: .eur), 5)
    }

    func testMissingRateThrows() throws {
        let rates = try ExchangeRates(base: .krw)
        XCTAssertThrowsError(try rates.convert(1, from: .eur, to: .krw)) { error in
            XCTAssertEqual(error as? ExchangeRateError, .missingRate(.eur))
        }
    }

    func testNonPositiveRateThrows() {
        XCTAssertThrowsError(try ExchangeRates(base: .krw, ratesToBase: [.usd: 0])) { error in
            XCTAssertEqual(error as? ExchangeRateError, .invalidRate(.usd))
        }
    }

    func testBaseRateOtherThanOneThrows() {
        XCTAssertThrowsError(try ExchangeRates(base: .krw, ratesToBase: [.krw: 2])) { error in
            XCTAssertEqual(error as? ExchangeRateError, .invalidRate(.krw))
        }
    }
}
