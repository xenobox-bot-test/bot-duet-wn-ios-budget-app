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

    func testTitleFindsItsOwnRecordsWhateverTheCaseAndSpaces() throws {
        let expenses = [
            expense("Gym", 50_000, day: 1), expense(" gym", 60_000, day: 2),
            expense("Gym", 999, .usd, day: 3), expense("Gym bag", 30_000, day: 4)
        ]
        let gym = try XCTUnwrap(TitleSpending.most(in: expenses).first)
        XCTAssertEqual(expenses.filter(gym.id.matches).map(\.money.minorUnits), [50_000, 60_000])
    }

    func testPeriodIsTheYearUntilToday() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
        }
        func period(_ year: Int) throws -> Range<Date>? {
            try TitleSpending.period(
                yearOf: date(year, 6, 1), today: date(2026, 3, 10).addingTimeInterval(60), calendar: calendar
            )
        }
        XCTAssertEqual(try period(2026), try date(2026, 1, 1)..<date(2026, 3, 11))
        XCTAssertEqual(try period(2025), try date(2025, 1, 1)..<date(2026, 1, 1))
        XCTAssertNil(try period(2027))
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
