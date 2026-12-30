import XCTest
@testable import SubscriptionBudget

final class ReceiptTotalTests: XCTestCase {
    func testTheAmountPaidWinsOverTheTotal() {
        XCTAssertEqual(total(["우유 3,200", "합계 32,000원", "할인 합계 2,000", "결제금액 30,000원"]), 30_000)
        XCTAssertEqual(total(["우유 3,200", "합 계 32,000", "부가세 2,909"]), 32_000)
        XCTAssertEqual(total(["과세 합계 29,091", "총 액 32,000"]), 32_000)
    }

    func testWordsAndAmountsOnTheSameRowBelongTogether() {
        let pieces = [
            piece("32,000", x: 0.7, y: 0.201),
            piece("4,500", x: 0.7, y: 0.4),
            piece("합계", x: 0.1, y: 0.2),
            piece("커피", x: 0.1, y: 0.4),
            piece("2", x: 0.5, y: 0.199)
        ]
        XCTAssertEqual(ReceiptTotal.rows(of: pieces), ["커피 4,500", "합계 2 32,000"])
        XCTAssertEqual(ReceiptTotal.money(in: pieces), Money(minorUnits: 32_000, currency: .krw))
    }

    func testAmountsReadWithStrayMarksAreUnderstood() {
        XCTAssertEqual(total(["합계 1, 234, 500 원"]), 1_234_500)
        XCTAssertEqual(total(["합계 12.500"]), 12_500)
        XCTAssertEqual(total(["합계 3 9,900"]), 9_900)
        XCTAssertEqual(total(["합계 8500원"]), 8_500)
    }

    func testReceiptsWithoutATotalGiveNothing() {
        XCTAssertNil(total([]))
        XCTAssertNil(total(["커피 4,500", "2026.12.30 09:30"]))
        XCTAssertNil(total(["합계", "수량 합계 3"]))
        XCTAssertNil(total(["합계 99999999999999999999"]))
    }

    func testTheTotalIsReadFromAPhoto() throws {
        let size = CGSize(width: 900, height: 1_200)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let photo = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.8) { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 48), .foregroundColor: UIColor.black
            ]
            let texts: [(String, CGFloat, CGFloat)] = [
                ("우유", 60, 200), ("3,200", 620, 200), ("합계", 60, 600), ("32,000", 620, 600)
            ]
            for (text, x, y) in texts {
                (text as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: attributes)
            }
        }
        let pieces = try ReceiptReader.pieces(in: photo)
        XCTAssertEqual(
            ReceiptTotal.money(in: pieces),
            Money(minorUnits: 32_000, currency: .krw),
            "\(pieces.map(\.text))"
        )
    }

    func testTheAmountReadFillsTheDraft() {
        var draft = ExpenseDraft(today: .now)
        draft.currency = .usd
        draft.fillAmount(Money(minorUnits: 32_000, currency: .krw), locale: Locale(identifier: "ko_KR"))
        XCTAssertEqual(draft.amountText, "32000")
        XCTAssertEqual(draft.currency, .krw)
    }

    private func total(_ rows: [String]) -> Int? {
        let pieces = rows.enumerated().map { index, text in
            piece(text, x: 0.1, y: 0.9 - Double(index) * 0.1)
        }
        return ReceiptTotal.money(in: pieces)?.minorUnits
    }

    private func piece(_ text: String, x: Double, y: Double) -> ReceiptPiece {
        ReceiptPiece(text: text, box: CGRect(x: x, y: y, width: 0.2, height: 0.03))
    }
}
