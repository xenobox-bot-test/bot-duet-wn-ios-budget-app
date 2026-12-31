import XCTest
@testable import SubscriptionBudget

final class YearlyPlanTests: XCTestCase {
    private let locale = Locale(identifier: "ko_KR")

    func testCheaperYearlyPlanSaysWhenItPaysOff() throws {
        let plan = try XCTUnwrap(plan(109_000, insteadOf: 10_900))
        XCTAssertEqual(plan.currentCost, won(130_800))
        XCTAssertEqual(plan.monthlyShare, won(9_083))
        XCTAssertEqual(plan.cheaperAfterMonths, 10)
        XCTAssertEqual(plan.headline(locale: locale), "1년에 ₩21,800 아껴요 (16%)")
    }

    func testPlanThatCostsTheSameOrMoreIsNotASaving() throws {
        let same = try XCTUnwrap(plan(120_000, insteadOf: 10_000))
        XCTAssertEqual(same.headline(locale: locale), "1년 비용이 같아요")
        XCTAssertNil(same.cheaperAfterMonths)
        let dearer = try XCTUnwrap(plan(125_000, insteadOf: 10_000))
        XCTAssertEqual(dearer.headline(locale: locale), "1년에 ₩5,000 더 내요")
        XCTAssertNil(dearer.cheaperAfterMonths)
    }

    func testLongerCyclesCompareAWholeYear() throws {
        let quarterly = try XCTUnwrap(plan(40_000, insteadOf: 12_000, every: .quarterly))
        XCTAssertEqual(quarterly.currentCost, won(48_000))
        XCTAssertEqual(quarterly.saving, won(8_000))
        XCTAssertNil(quarterly.cheaperAfterMonths)
    }

    func testAmountsThatCannotBeComparedHaveNoPlan() {
        XCTAssertNil(plan(0, insteadOf: 10_000))
        XCTAssertNil(plan(10_000, insteadOf: 0))
        XCTAssertNil(plan(10_000, insteadOf: .max))
        XCTAssertNil(YearlyPlan(
            price: Money(minorUnits: 9_900, currency: .usd),
            insteadOf: RecurringCharge(money: won(10_000), cycle: .monthly)
        ))
    }

    private func plan(
        _ price: Int, insteadOf amount: Int, every cycle: BillingCycle = .monthly
    ) -> YearlyPlan? {
        YearlyPlan(price: won(price), insteadOf: RecurringCharge(money: won(amount), cycle: cycle))
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }
}
