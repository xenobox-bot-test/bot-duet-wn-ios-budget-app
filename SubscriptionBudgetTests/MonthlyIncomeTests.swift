import XCTest
@testable import SubscriptionBudget

final class MonthlyIncomeTests: XCTestCase {
    private let korean = Locale(identifier: "ko_KR")
    private var calendar = Calendar(identifier: .gregorian)

    override func setUpWithError() throws {
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testRaiseLeavesEarlierMonthsAsTheyWere() throws {
        var income = MonthlyIncome()
        try income.set("3000000", fromMonthOf: date(2026, 10), calendar: calendar, locale: korean)
        try income.set("3,200,000", fromMonthOf: date(2027, 1), calendar: calendar, locale: korean)
        XCTAssertEqual(
            try [date(2026, 8), date(2026, 12), date(2027, 1), date(2027, 5)].map {
                income.money(inMonthOf: $0, calendar: calendar)?.minorUnits
            },
            [3_000_000, 3_000_000, 3_200_000, 3_200_000]
        )
        XCTAssertEqual(MonthlyIncome(rawValue: income.rawValue), income)
    }

    func testClearedIncomeStopsFromThatMonth() throws {
        var income = MonthlyIncome()
        try income.set("3000000", fromMonthOf: date(2026, 10), calendar: calendar, locale: korean)
        try income.set("", fromMonthOf: date(2026, 12), calendar: calendar, locale: korean)
        XCTAssertNil(income.money(inMonthOf: try date(2026, 12), calendar: calendar))
        XCTAssertEqual(
            income.money(inMonthOf: try date(2026, 11), calendar: calendar)?.minorUnits, 3_000_000
        )

        var typedAndCleared = MonthlyIncome()
        for text in ["3", "30", "3", ""] {
            try typedAndCleared.set(text, fromMonthOf: date(2026, 12), calendar: calendar, locale: korean)
        }
        XCTAssertEqual(typedAndCleared, MonthlyIncome())
    }

    func testBrokenStoresAreRefused() {
        for raw in ["24323", "24323=-1", "x=100", "24323=x", "24323=1=2"] {
            XCTAssertNil(MonthlyIncome(rawValue: raw), raw)
        }
        XCTAssertEqual(MonthlyIncome(rawValue: ""), MonthlyIncome())
    }

    func testBalanceSaysWhatIsLeftOrOverspent() {
        let left = IncomeBalance(income: won(3_000_000), spent: won(1_001_000))
        XCTAssertEqual(left?.difference, won(1_999_000))
        XCTAssertEqual(left?.savedPercent, 66)
        XCTAssertEqual(left?.isOverspent, false)

        let over = IncomeBalance(income: won(1_000_000), spent: won(1_250_000))
        XCTAssertEqual(over?.difference, won(250_000))
        XCTAssertEqual(over?.savedPercent, 0)
        XCTAssertEqual(over?.isOverspent, true)

        XCTAssertEqual(IncomeBalance(income: won(100), spent: won(100))?.isOverspent, false)
        XCTAssertNil(IncomeBalance(income: nil, spent: won(100)))
        XCTAssertNil(IncomeBalance(income: won(100), spent: nil))
    }

    func testSavingGoalSaysWhatIsLeftOrMissing() throws {
        let balance = try XCTUnwrap(IncomeBalance(income: won(3_000_000), spent: won(2_400_000)))
        let reached = SavingProgress(balance: balance, goal: won(500_000))
        XCTAssertEqual(reached?.difference, won(100_000))
        XCTAssertEqual(reached?.isReached, true)
        let missed = SavingProgress(balance: balance, goal: won(1_000_000))
        XCTAssertEqual(missed?.difference, won(400_000))
        XCTAssertEqual(missed?.isReached, false)
        XCTAssertEqual(SavingProgress(balance: balance, goal: won(600_000))?.isReached, true)

        let overspent = try XCTUnwrap(IncomeBalance(income: won(1_000_000), spent: won(1_200_000)))
        XCTAssertEqual(SavingProgress(balance: overspent, goal: won(300_000))?.difference, won(500_000))
        XCTAssertNil(SavingProgress(balance: balance, goal: nil))
    }

    func testSavingGoalDoesNotReachMonthsBeforeItWasSet() throws {
        var goal = MonthlyIncome()
        try goal.set("500000", fromMonthOf: date(2026, 12), calendar: calendar, locale: korean)
        XCTAssertNil(goal.savingGoal(inMonthOf: try date(2026, 11), calendar: calendar))
        XCTAssertEqual(goal.savingGoal(inMonthOf: try date(2026, 12), calendar: calendar), won(500_000))
        XCTAssertEqual(goal.savingGoal(inMonthOf: try date(2027, 3), calendar: calendar), won(500_000))
    }

    func testShareSaysHowMuchOfTheIncomeACostTakes() {
        let texts = [(45_700, 4_000_000), (400_000, 4_000_000), (1_000, 4_000_000), (6_000, 4_000)].map {
            IncomeShare(cost: won($0.0), income: won($0.1))?.formatted(locale: korean)
        }
        XCTAssertEqual(texts, ["1.1%", "10%", "0.1%보다 적음", "150%"])
        XCTAssertNil(IncomeShare(cost: won(0), income: won(100)))
        XCTAssertNil(IncomeShare(cost: won(100), income: nil))
        XCTAssertNil(IncomeShare(cost: nil, income: won(100)))
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }

    private func date(_ year: Int, _ month: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: 15)))
    }
}
