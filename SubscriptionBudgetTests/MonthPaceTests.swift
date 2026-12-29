import XCTest
@testable import SubscriptionBudget

final class MonthPaceTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testSpendingAddsUpDayByDayUntilToday() throws {
        let pace = try XCTUnwrap(
            self.pace(
                [
                    expense(1_000, 12, 1, hour: 0), expense(2_000, 12, 3, hour: 23), expense(9_000, 12, 5),
                    expense(500, 11, 2), expense(700, 11, 30, hour: 23), expense(4_000, 10, 31)
                ],
                today: date(2026, 12, 4, hour: 9)
            )
        )
        let series = try XCTUnwrap(pace.series.first)
        XCTAssertEqual(pace.dayCount, 4)
        XCTAssertEqual(pace.series.count, 1)
        XCTAssertEqual(series.current.map(\.minorUnits), [1_000, 1_000, 3_000, 3_000])
        XCTAssertEqual(series.previous.count, 30)
        XCTAssertEqual(series.previous(through: 1), won(0))
        XCTAssertEqual(series.previous(through: 29), won(500))
        XCTAssertEqual(series.previous(through: 31), won(1_200))
        XCTAssertEqual(pace.previousMonth, try date(2026, 11, 1))
    }

    func testSubscriptionsCountOnTheirPaymentDay() throws {
        let start = try date(2026, 10, 10)
        let music = RecurringSubscription(
            name: "Music",
            money: won(10_900),
            billingCycle: .monthly,
            startedAt: start,
            nextRenewalAt: start,
            timeZone: calendar.timeZone
        )
        let early = try self.pace([], [music], today: date(2026, 12, 9))
        XCTAssertEqual(early?.series.first?.current(through: 9), won(0))
        XCTAssertEqual(early?.series.first?.previous(through: 10), won(10_900))
        let later = try self.pace([], [music], today: date(2026, 12, 10))
        XCTAssertEqual(later?.series.first?.current(through: 10), won(10_900))
    }

    func testPastMonthIsWholeAndCurrenciesStayApart() throws {
        let dollars = DatedAmount(
            money: Money(minorUnits: 999, currency: .usd), date: try date(2026, 10, 15)
        )
        let past = try XCTUnwrap(
            self.pace([dollars, expense(1_000, 11, 1)], month: 11, today: date(2026, 12, 4))
        )
        XCTAssertEqual(past.dayCount, 30)
        XCTAssertEqual(past.series.map(\.currency), [.krw, .usd])
        XCTAssertEqual(past.series.last?.current(through: 30).minorUnits, 0)
        XCTAssertEqual(past.series.last?.previous(through: 15).minorUnits, 999)
    }

    func testNothingIsShownForAMonthAheadOrWithoutRecords() throws {
        XCTAssertNil(try self.pace([expense(1_000, 12, 1)], today: date(2026, 11, 30)))
        XCTAssertEqual(try self.pace([], today: date(2026, 12, 4))?.series, [])
    }

    private func pace(
        _ expenses: [DatedAmount],
        _ subscriptions: [RecurringSubscription] = [],
        month: Int = 12,
        today: Date
    ) throws -> MonthPace? {
        try MonthPace(
            expenses: expenses,
            subscriptions: subscriptions.map { try $0.planned(in: calendar) },
            monthOf: date(2026, month, 1),
            today: today,
            calendar: calendar
        )
    }

    private func expense(_ amount: Int, _ month: Int, _ day: Int, hour: Int = 12) throws -> DatedAmount {
        DatedAmount(money: won(amount), date: try date(2026, month, day, hour: hour))
    }

    private func won(_ amount: Int) -> Money {
        Money(minorUnits: amount, currency: .krw)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) throws -> Date {
        try XCTUnwrap(
            calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))
        )
    }
}
