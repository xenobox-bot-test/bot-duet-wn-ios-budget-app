import XCTest
@testable import SubscriptionBudget

final class RenewalScheduleTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testMonthEndBillingReturnsToDay31AfterShortMonth() throws {
        let schedule = RenewalSchedule(
            cycle: .monthly,
            startedAt: try date(2027, 1, 31),
            nextRenewalAt: try date(2027, 2, 28)
        )
        let dates = try [(2027, 2), (2027, 3), (2027, 4), (2028, 2)].map {
            schedule.paymentDate(inMonthOf: try date($0.0, $0.1, 1), calendar: calendar)
        }
        XCTAssertEqual(
            dates,
            [
                try date(2027, 2, 28),
                try date(2027, 3, 31),
                try date(2027, 4, 30),
                try date(2028, 2, 29)
            ]
        )
    }

    func testLeapDayYearlyBillingUsesFebruaryEnd() throws {
        let schedule = RenewalSchedule(
            cycle: .yearly,
            startedAt: try date(2024, 2, 29),
            nextRenewalAt: try date(2025, 2, 28)
        )
        XCTAssertEqual(
            schedule.nextPayment(onOrAfter: try date(2026, 3, 1), calendar: calendar),
            try date(2027, 2, 28)
        )
        XCTAssertEqual(
            schedule.nextPayment(onOrAfter: try date(2027, 3, 1), calendar: calendar),
            try date(2028, 2, 29)
        )
    }

    func testQuarterlyAndHalfYearlyBillingSkipTheMonthsBetween() throws {
        func paidMonths(_ cycle: BillingCycle) throws -> [Int] {
            let start = try date(2026, 11, 30)
            let schedule = RenewalSchedule(cycle: cycle, startedAt: start, nextRenewalAt: start)
            return try (1...12).filter {
                schedule.paymentDate(inMonthOf: try date(2027, $0, 1), calendar: calendar) != nil
            }
        }
        XCTAssertEqual(try paidMonths(.quarterly), [2, 5, 8, 11])
        XCTAssertEqual(try paidMonths(.halfYearly), [5, 11])

        let schedule = RenewalSchedule(
            cycle: .quarterly,
            startedAt: try date(2026, 11, 30),
            nextRenewalAt: try date(2026, 11, 30)
        )
        XCTAssertEqual(
            schedule.nextPayment(onOrAfter: try date(2026, 12, 1), calendar: calendar), try date(2027, 2, 28)
        )
        XCTAssertEqual(
            schedule.nextPayment(onOrAfter: try date(2027, 3, 1), calendar: calendar), try date(2027, 5, 30)
        )
    }

    func testCenturyYearIsNotLeap() throws {
        let schedule = RenewalSchedule(
            cycle: .yearly,
            startedAt: try date(2096, 2, 29),
            nextRenewalAt: try date(2096, 2, 29)
        )
        XCTAssertEqual(
            schedule.nextPayment(onOrAfter: try date(2099, 12, 1), calendar: calendar),
            try date(2100, 2, 28)
        )
    }

    func testExplicitRenewalDayOverridesStartDay() throws {
        let schedule = RenewalSchedule(
            cycle: .monthly,
            startedAt: try date(2027, 1, 10),
            nextRenewalAt: try date(2027, 2, 15)
        )
        XCTAssertEqual(
            schedule.paymentDate(inMonthOf: try date(2027, 3, 1), calendar: calendar),
            try date(2027, 3, 15)
        )
    }

    func testNextPaymentIncludesTodayAndKeepsFutureRenewal() throws {
        let schedule = RenewalSchedule(
            cycle: .monthly,
            startedAt: try date(2026, 10, 25),
            nextRenewalAt: try date(2026, 11, 25)
        )
        let christmasEvening = try date(2026, 12, 25).addingTimeInterval(70_000)
        XCTAssertEqual(
            schedule.nextPayment(onOrAfter: christmasEvening, calendar: calendar),
            try date(2026, 12, 25)
        )
        XCTAssertEqual(
            schedule.nextPayment(onOrAfter: try date(2026, 12, 26), calendar: calendar),
            try date(2027, 1, 25)
        )
        XCTAssertEqual(
            schedule.nextPayment(onOrAfter: try date(2026, 9, 1), calendar: calendar),
            try date(2026, 11, 25)
        )
    }

    func testYearlyRollForwardStaysOnRenewalMonth() throws {
        let schedule = RenewalSchedule(
            cycle: .yearly,
            startedAt: try date(2023, 6, 30),
            nextRenewalAt: try date(2024, 6, 30)
        )
        XCTAssertEqual(
            schedule.nextPayment(onOrAfter: try date(2026, 7, 1), calendar: calendar),
            try date(2027, 6, 30)
        )
        XCTAssertEqual(
            schedule.nextPayment(onOrAfter: try date(2026, 2, 1), calendar: calendar),
            try date(2026, 6, 30)
        )
    }

    func testSkippedPaymentsCountFromThePauseToToday() throws {
        func count(_ cycle: BillingCycle, pausedAt: Date?, today: Date) throws -> Int {
            RenewalSchedule(
                cycle: cycle,
                startedAt: try date(2025, 1, 31),
                nextRenewalAt: try date(2026, 1, 31),
                pausedAt: pausedAt
            ).skippedPaymentCount(until: today, calendar: calendar)
        }
        let pause = try date(2026, 1, 31).addingTimeInterval(3_600)
        XCTAssertEqual(try count(.monthly, pausedAt: pause, today: date(2026, 2, 27)), 0)
        XCTAssertEqual(try count(.monthly, pausedAt: pause, today: date(2026, 2, 28)), 1)
        XCTAssertEqual(try count(.monthly, pausedAt: pause, today: date(2026, 12, 30)), 10)
        XCTAssertEqual(try count(.yearly, pausedAt: pause, today: date(2027, 1, 30)), 0)
        XCTAssertEqual(try count(.yearly, pausedAt: pause, today: date(2027, 1, 31)), 1)
        XCTAssertEqual(try count(.monthly, pausedAt: pause, today: date(2025, 12, 31)), 0)
        XCTAssertEqual(try count(.monthly, pausedAt: nil, today: date(2026, 12, 30)), 0)
    }

    func testPausingSavesThePriceOfEverySkippedPayment() throws {
        let start = try date(2026, 1, 10)
        let subscription = RecurringSubscription(
            name: "Music",
            money: Money(minorUnits: 10_900, currency: .krw),
            billingCycle: .monthly,
            startedAt: start,
            nextRenewalAt: start,
            timeZone: calendar.timeZone
        )
        let today = try date(2026, 6, 10)
        XCTAssertNil(subscription.savedByPausing(until: today, calendar: calendar))
        subscription.setActive(false, at: try date(2026, 3, 11))
        XCTAssertEqual(
            subscription.savedByPausing(until: today, calendar: calendar),
            Money(minorUnits: 32_700, currency: .krw)
        )
        XCTAssertNil(subscription.savedByPausing(until: try date(2026, 4, 9), calendar: calendar))
        subscription.setActive(true, at: today)
        XCTAssertNil(subscription.savedByPausing(until: today, calendar: calendar))
    }

    func testPausedScheduleKeepsPaymentsUntilPause() throws {
        let schedule = RenewalSchedule(
            cycle: .monthly,
            startedAt: try date(2026, 9, 10),
            nextRenewalAt: try date(2026, 10, 10),
            pausedAt: try date(2026, 11, 10).addingTimeInterval(3_600)
        )
        let dates = try [9, 10, 11, 12].map {
            schedule.paymentDate(inMonthOf: try date(2026, $0, 1), calendar: calendar)
        }
        XCTAssertEqual(
            dates,
            [try date(2026, 9, 10), try date(2026, 10, 10), try date(2026, 11, 10), nil]
        )
    }

    func testResumedScheduleSkipsOnlyPausedPayments() throws {
        let schedule = RenewalSchedule(
            cycle: .monthly,
            startedAt: try date(2026, 1, 10),
            nextRenewalAt: try date(2026, 2, 10),
            pauses: [
                PausePeriod(
                    pausedAt: try date(2026, 2, 10).addingTimeInterval(3_600),
                    resumedAt: try date(2026, 4, 10).addingTimeInterval(3_600)
                ),
                PausePeriod(pausedAt: try date(2026, 5, 20), resumedAt: try date(2026, 6, 20))
            ]
        )
        let paidMonths = try (1...7).filter {
            schedule.paymentDate(inMonthOf: try date(2026, $0, 1), calendar: calendar) != nil
        }
        XCTAssertEqual(paidMonths, [1, 2, 4, 5, 7])
    }

    func testSuggestedRenewalStartsOneCycleAfterStart() throws {
        let today = try date(2027, 1, 31)
        XCTAssertEqual(try suggestion(start: today, cycle: .monthly, today: today), try date(2027, 2, 28))
        XCTAssertEqual(try suggestion(start: today, cycle: .yearly, today: today), try date(2028, 1, 31))
    }

    func testSuggestedRenewalForOldStartIsUpcoming() throws {
        let start = try date(2024, 1, 31)
        XCTAssertEqual(
            try suggestion(start: start, cycle: .monthly, today: date(2027, 2, 1)),
            try date(2027, 2, 28)
        )
    }

    func testMonthsStayApartWhereTheFirstDayHasNoMidnight() throws {
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Asuncion"))
        let schedule = RenewalSchedule(
            cycle: .monthly,
            startedAt: try date(2023, 9, 10),
            nextRenewalAt: try date(2023, 10, 10)
        )
        let payments = try (8...12).map {
            schedule.paymentDate(inMonthOf: try date(2023, $0, 1), calendar: calendar)
        }
        XCTAssertEqual(
            payments, [nil] + (try (9...12).map { try date(2023, $0, 10) })
        )
        XCTAssertEqual(
            schedule.nextPayment(onOrAfter: try date(2023, 11, 11), calendar: calendar),
            try date(2023, 12, 10)
        )
    }

    func testPaymentOnThePausedDayIsKeptWhereTheFirstDayHasNoMidnight() throws {
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Asuncion"))
        let schedule = RenewalSchedule(
            cycle: .monthly,
            startedAt: try date(2023, 9, 10),
            nextRenewalAt: try date(2023, 10, 10),
            pausedAt: try date(2023, 10, 10)
        )
        let october = try date(2023, 10, 1)
        XCTAssertNotNil(schedule.paymentDate(inMonthOf: october, calendar: calendar))
    }

    private func suggestion(start: Date, cycle: BillingCycle, today: Date) throws -> Date {
        RenewalSchedule.suggestedRenewal(
            startedAt: start,
            cycle: cycle,
            today: today,
            calendar: calendar
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
