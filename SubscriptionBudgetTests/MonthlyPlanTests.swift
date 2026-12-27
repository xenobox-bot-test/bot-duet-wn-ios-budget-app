import XCTest
@testable import SubscriptionBudget

final class MonthlyPlanTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        calendar.firstWeekday = 1
    }

    func testMonthlyPaymentAppearsBeforeAndAfterNextRenewal() throws {
        let schedule = RenewalSchedule(
            cycle: .monthly,
            startedAt: try date(2026, 11, 10),
            nextRenewalAt: try date(2027, 1, 10)
        )
        XCTAssertNil(schedule.paymentDate(inMonthOf: try date(2026, 10, 1), calendar: calendar))
        XCTAssertEqual(
            schedule.paymentDate(inMonthOf: try date(2026, 11, 30), calendar: calendar),
            try date(2026, 11, 10)
        )
        XCTAssertEqual(
            schedule.paymentDate(inMonthOf: try date(2028, 3, 1), calendar: calendar),
            try date(2028, 3, 10)
        )
    }

    func testYearlyPaymentAppearsOnlyInRenewalMonth() throws {
        let schedule = RenewalSchedule(
            cycle: .yearly,
            startedAt: try date(2025, 5, 3),
            nextRenewalAt: try date(2027, 5, 3)
        )
        XCTAssertNil(schedule.paymentDate(inMonthOf: try date(2027, 4, 3), calendar: calendar))
        XCTAssertEqual(
            schedule.paymentDate(inMonthOf: try date(2026, 5, 20), calendar: calendar),
            try date(2026, 5, 3)
        )
    }

    func testPaymentOnStartDayIsIncludedWhenStartTimeIsLater() throws {
        let day = try date(2026, 12, 25)
        let schedule = RenewalSchedule(
            cycle: .monthly,
            startedAt: day.addingTimeInterval(50_000),
            nextRenewalAt: day
        )
        XCTAssertEqual(schedule.paymentDate(inMonthOf: day, calendar: calendar), day)
    }

    func testRemainingPaymentsStartWithTodayAndOnlyInThisMonth() throws {
        let subscriptions = try [("A", 5), ("B", 20), ("C", 28)].map {
            try subscription($0.0, Money(minorUnits: 100, currency: .krw), day: $0.1)
        }
        let plan = MonthlyPlan(
            subscriptions: subscriptions, monthOf: try date(2026, 12, 1), calendar: calendar
        )
        let evening = try date(2026, 12, 20).addingTimeInterval(80_000)

        XCTAssertEqual(
            plan.remainingPayments(from: evening, calendar: calendar)?.map(\.name), ["B", "C"]
        )
        XCTAssertEqual(plan.pastPayments(before: evening, calendar: calendar).map(\.name), ["A"])
        XCTAssertEqual(plan.pastPayments(before: try date(2027, 1, 1), calendar: calendar), [])
        XCTAssertEqual(plan.remainingPayments(from: try date(2026, 12, 29), calendar: calendar), [])
        XCTAssertNil(plan.remainingPayments(from: try date(2027, 1, 1), calendar: calendar))
        XCTAssertNil(plan.remainingPayments(from: try date(2026, 11, 30), calendar: calendar))
    }

    func testPlanSortsPaymentsAndSeparatesCurrencies() throws {
        let plan = MonthlyPlan(
            subscriptions: [
                try subscription("Z", Money(minorUnits: 500, currency: .usd), day: 20),
                try subscription("B", Money(minorUnits: 3_000, currency: .krw), day: 5),
                try subscription("A", Money(minorUnits: 7_000, currency: .krw), day: 5)
            ],
            monthOf: try date(2026, 12, 25),
            calendar: calendar
        )
        XCTAssertEqual(plan.month, try date(2026, 12, 1))
        XCTAssertEqual(plan.payments.map(\.name), ["A", "B", "Z"])
        XCTAssertEqual(
            plan.payments(on: try date(2026, 12, 5), calendar: calendar).map(\.name),
            ["A", "B"]
        )
        XCTAssertEqual(
            try plan.totalsByCurrency(),
            [Money(minorUnits: 10_000, currency: .krw), Money(minorUnits: 500, currency: .usd)]
        )
    }

    func testGridAlignsFirstDayAndFillsWeeks() throws {
        let december = MonthGrid.cells(monthOf: try date(2026, 12, 25), calendar: calendar)
        XCTAssertEqual(december.count, 35)
        XCTAssertEqual(december.firstIndex { $0 != nil }, 2)
        XCTAssertEqual(december[2], try date(2026, 12, 1))
        XCTAssertEqual(december.compactMap { $0 }.count, 31)

        calendar.firstWeekday = 2
        let mondayFirst = MonthGrid.cells(monthOf: try date(2026, 12, 25), calendar: calendar)
        XCTAssertEqual(mondayFirst.firstIndex { $0 != nil }, 1)
        XCTAssertEqual(
            MonthGrid.weekdaySymbols(calendar: calendar).first,
            calendar.veryShortStandaloneWeekdaySymbols[1]
        )
    }

    func testGridHandlesLeapFebruary() throws {
        let cells = MonthGrid.cells(monthOf: try date(2028, 2, 1), calendar: calendar)
        XCTAssertEqual(cells.compactMap { $0 }.count, 29)
        XCTAssertTrue(cells.count.isMultiple(of: 7))
    }

    private func subscription(_ name: String, _ money: Money, day: Int) throws -> PlannedSubscription {
        PlannedSubscription(
            id: UUID(),
            name: name,
            category: .other,
            money: money,
            schedule: RenewalSchedule(
                cycle: .monthly,
                startedAt: try date(2026, 1, 1),
                nextRenewalAt: try date(2026, 12, day)
            )
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
