import XCTest
@testable import SubscriptionBudget

final class RefundTests: XCTestCase {
    private let locale = Locale(identifier: "ko_KR")

    func testRefundLowersTheAmountAndIsWrittenInTheNote() {
        var draft = makeDraft(amount: "30000")
        XCTAssertTrue(draft.takeOffRefund("12,000", locale: locale))
        XCTAssertEqual(draft.amountText, "18000")
        XCTAssertEqual(draft.note, "환불 ₩12,000")
        XCTAssertTrue(draft.takeOffRefund("3000", locale: locale))
        XCTAssertEqual(draft.amountText, "15000")
        XCTAssertEqual(draft.note, "환불 ₩12,000\n환불 ₩3,000")
    }

    func testRefundKeepsTheCurrencyAndTheNote() {
        var draft = makeDraft(amount: "20.50")
        draft.currency = .usd
        draft.note = "신발 "
        XCTAssertTrue(draft.takeOffRefund("0.75", locale: locale))
        XCTAssertEqual(draft.amountText, "19.75")
        XCTAssertEqual(draft.currency, .usd)
        XCTAssertEqual(draft.note, "신발\n환불 US$0.75")
    }

    func testRefundThatIsNotSmallerThanTheAmountChangesNothing() {
        for text in ["30000", "30001", "0", "-1", "", "abc", "1.5"] {
            var draft = makeDraft(amount: "30000")
            let before = draft
            XCTAssertFalse(draft.takeOffRefund(text, locale: locale), text)
            XCTAssertEqual(draft, before, text)
        }
    }

    private func makeDraft(amount: String) -> ExpenseDraft {
        var draft = ExpenseDraft(today: Date(timeIntervalSince1970: 0))
        draft.amountText = amount
        return draft
    }
}
