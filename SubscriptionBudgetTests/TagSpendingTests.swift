import XCTest
@testable import SubscriptionBudget

final class TagSpendingTests: XCTestCase {
    func testEachTagIsAddedUpAndTheLargestComesFirst() throws {
        let tags = try TagSpending.all(in: [
            expense("#선물", 30_000),
            expense("항공권 #제주", 200_000),
            expense("#제주 #선물", 50_000),
            expense("#제주 #제주", 1_000),
            expense("#해외", 9_900, .usd),
            expense("태그 없음", 999_999)
        ])
        XCTAssertEqual(tags.map(\.tag), ["#제주", "#선물", "#해외"])
        XCTAssertEqual(tags.map(\.count), [3, 2, 1])
        XCTAssertEqual(tags.map { $0.totals.map(\.minorUnits) }, [[251_000], [80_000], [9_900]])
        XCTAssertEqual(try TagSpending.all(in: [expense("", 1_000)]), [])
    }

    private func expense(_ note: String, _ amount: Int, _ currency: Currency = .krw) -> ValidExpense {
        ValidExpense(
            title: "x",
            money: Money(minorUnits: amount, currency: currency),
            spentAt: Date(timeIntervalSince1970: 0),
            category: .other,
            note: note
        )
    }
}
