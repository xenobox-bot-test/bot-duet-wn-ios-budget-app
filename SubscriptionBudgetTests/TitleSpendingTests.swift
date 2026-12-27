import XCTest
@testable import SubscriptionBudget

final class TitleSpendingTests: XCTestCase {
    func testRepeatedTitlesAreAddedUpAndSortedByMoney() throws {
        let expenses = [
            expense("커피", 4_500, day: 1), expense("커피 ", 5_000, day: 3), expense("커피", 4_600, day: 2),
            expense("Gym", 50_000, day: 1), expense("gym", 50_000, day: 2),
            expense("책", 90_000, day: 1),
            expense("App", 999, .usd, day: 1), expense("App", 999, .usd, day: 2)
        ]
        let most = try TitleSpending.most(in: expenses)
        XCTAssertEqual(most.map(\.title), ["gym", "커피 ", "App"])
        XCTAssertEqual(most.map(\.count), [2, 3, 2])
        XCTAssertEqual(most.map(\.money.minorUnits), [100_000, 14_100, 1_998])
    }

    func testCurrenciesStayApartAndOnlyAFewAreShown() throws {
        XCTAssertEqual(
            try TitleSpending.most(in: [expense("App", 1_000, day: 1), expense("App", 999, .usd, day: 2)]), []
        )
        let many = (0..<8).flatMap { index in
            (1...2).map { expense("지출 \(index)", 1_000 + index, day: $0) }
        }
        XCTAssertEqual(
            try TitleSpending.most(in: many).map(\.title), (3...7).reversed().map { "지출 \($0)" }
        )
        XCTAssertEqual(try TitleSpending.most(in: []), [])
    }

    private func expense(
        _ title: String,
        _ amount: Int,
        _ currency: Currency = .krw,
        day: Int
    ) -> ValidExpense {
        ValidExpense(
            title: title,
            money: Money(minorUnits: amount, currency: currency),
            spentAt: Date(timeIntervalSince1970: Double(day) * 86_400),
            category: .other,
            note: ""
        )
    }
}
