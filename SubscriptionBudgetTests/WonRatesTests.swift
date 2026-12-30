import XCTest
@testable import SubscriptionBudget

final class WonRatesTests: XCTestCase {
    private let korean = Locale(identifier: "ko_KR")

    func testForeignMoneyIsAddedInWon() {
        var rates = WonRates()
        rates.set("1,385.5", for: .usd, locale: korean)
        rates.set("920", for: .jpy, locale: korean)
        let won = Money(minorUnits: 10_000, currency: .krw)
        let dollars = Money(minorUnits: 1_050, currency: .usd)
        let yen = Money(minorUnits: 1_500, currency: .jpy)
        XCTAssertEqual(rates.total(of: [won, dollars])?.minorUnits, 24_548)
        XCTAssertEqual(rates.total(of: [won, yen])?.minorUnits, 23_800)
        XCTAssertNil(rates.total(of: [won, Money(minorUnits: 100, currency: .eur)]))
        XCTAssertEqual(WonRates().total(of: [won]), won)
    }

    func testRatesSurviveStoringAndShowAsTyped() throws {
        var rates = WonRates()
        rates.set("1385.5", for: .usd, locale: korean)
        rates.set("920", for: .jpy, locale: korean)
        let stored = try XCTUnwrap(WonRates(rawValue: rates.rawValue))
        XCTAssertEqual(stored, rates)
        XCTAssertEqual(stored.text(for: .usd, locale: korean), "1385.50")
        XCTAssertEqual(stored.text(for: .jpy, locale: korean), "920")
        XCTAssertEqual(stored.text(for: .eur, locale: korean), "")
        XCTAssertEqual(WonRates(rawValue: ""), WonRates())
    }

    func testBrokenTextAndStoresGiveNoRate() {
        var rates = WonRates()
        rates.set("1400", for: .usd, locale: korean)
        for text in ["", "0", "-1", "abc", "1.234"] {
            var copy = rates
            copy.set(text, for: .usd, locale: korean)
            XCTAssertEqual(copy, WonRates(), text)
        }
        for raw in ["USD", "USD=0", "KRW=100", "ABC=100", "USD=x"] {
            XCTAssertNil(WonRates(rawValue: raw), raw)
        }
    }

    func testOnlyForeignMoneyIsShownInWon() {
        var rates = WonRates()
        rates.set("1400", for: .usd, locale: korean)
        XCTAssertEqual(
            rates.won(for: Money(minorUnits: 1_250, currency: .usd)),
            Money(minorUnits: 17_500, currency: .krw)
        )
        XCTAssertNil(rates.won(for: Money(minorUnits: 1_250, currency: .eur)))
        XCTAssertNil(rates.won(for: Money(minorUnits: 1_250, currency: .krw)))
    }
}
