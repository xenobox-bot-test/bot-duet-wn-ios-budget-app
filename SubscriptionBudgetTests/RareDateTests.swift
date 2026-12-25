import XCTest
@testable import SubscriptionBudget

final class RareDateTests: XCTestCase {
    func testLateBillingDaysClampEveryMonthForTwentyYears() throws {
        let calendar = try calendar("Asia/Seoul")
        for day in 28...31 {
            let start = try date(2024, 1, day, in: calendar)
            let schedule = RenewalSchedule(cycle: .monthly, startedAt: start, nextRenewalAt: start)
            for offset in 0..<240 {
                let month = try date(2024, 1 + offset, 1, in: calendar)
                let length = try XCTUnwrap(calendar.range(of: .day, in: .month, for: month)).count
                let payment = try XCTUnwrap(schedule.paymentDate(inMonthOf: month, calendar: calendar))
                XCTAssertEqual(calendar.component(.day, from: payment), min(day, length))
                XCTAssertTrue(calendar.isDate(payment, equalTo: month, toGranularity: .month))
            }
        }
    }

    func testLeapDayYearlyBillingForTwentyYears() throws {
        let calendar = try calendar("Asia/Seoul")
        let start = try date(2024, 2, 29, in: calendar)
        let schedule = RenewalSchedule(cycle: .yearly, startedAt: start, nextRenewalAt: start)
        for year in 2024...2044 {
            let paid = try (1...12).compactMap {
                schedule.paymentDate(inMonthOf: try date(year, $0, 1, in: calendar), calendar: calendar)
            }
            let day = year.isMultiple(of: 4) ? 29 : 28
            XCTAssertEqual(paid, [try date(year, 2, day, in: calendar)])
        }
    }

    func testNextPaymentAgreesWithMonthlyPlanEveryDay() throws {
        let calendar = try calendar("Asia/Seoul")
        for (cycle, day) in [(BillingCycle.monthly, 31), (.monthly, 30), (.yearly, 29)] {
            let start = try date(2024, cycle == .yearly ? 2 : 1, day, in: calendar)
            let schedule = RenewalSchedule(cycle: cycle, startedAt: start, nextRenewalAt: start)
            let payments = try (0..<72).compactMap {
                schedule.paymentDate(
                    inMonthOf: try date(2024, 1 + $0, 1, in: calendar), calendar: calendar
                )
            }
            for offset in 0..<1_400 {
                let today = try XCTUnwrap(calendar.date(byAdding: .day, value: offset, to: start))
                XCTAssertEqual(
                    schedule.nextPayment(onOrAfter: today, calendar: calendar),
                    payments.first { $0 >= today }
                )
            }
        }
    }

    func testMonthsStayApartWhereTheFirstDayHasNoMidnight() throws {
        let calendar = try calendar("America/Asuncion")
        let schedule = RenewalSchedule(
            cycle: .monthly,
            startedAt: try date(2023, 9, 10, in: calendar),
            nextRenewalAt: try date(2023, 10, 10, in: calendar)
        )
        let payments = try (8...12).map {
            schedule.paymentDate(inMonthOf: try date(2023, $0, 1, in: calendar), calendar: calendar)
        }
        XCTAssertEqual(
            payments, [nil] + (try (9...12).map { try date(2023, $0, 10, in: calendar) })
        )
        XCTAssertEqual(
            schedule.nextPayment(onOrAfter: try date(2023, 11, 11, in: calendar), calendar: calendar),
            try date(2023, 12, 10, in: calendar)
        )
    }

    func testPaymentOnThePausedDayIsKeptWhereTheFirstDayHasNoMidnight() throws {
        let calendar = try calendar("America/Asuncion")
        let schedule = RenewalSchedule(
            cycle: .monthly,
            startedAt: try date(2023, 9, 10, in: calendar),
            nextRenewalAt: try date(2023, 10, 10, in: calendar),
            pausedAt: try date(2023, 10, 10, in: calendar)
        )
        let october = try date(2023, 10, 1, in: calendar)
        XCTAssertNotNil(schedule.paymentDate(inMonthOf: october, calendar: calendar))
    }

    func testOtherYearNumberingKeepsTheSameDays() throws {
        let gregorian = try calendar("Asia/Seoul")
        let schedule = RenewalSchedule(
            cycle: .yearly,
            startedAt: try date(2016, 2, 29, in: gregorian),
            nextRenewalAt: try date(2017, 2, 28, in: gregorian)
        )
        for identifier in [Calendar.Identifier.buddhist, .japanese] {
            var other = Calendar(identifier: identifier)
            other.timeZone = gregorian.timeZone
            for year in 2016...2028 {
                let month = try date(year, 2, 1, in: gregorian)
                XCTAssertEqual(
                    schedule.paymentDate(inMonthOf: month, calendar: other),
                    schedule.paymentDate(inMonthOf: month, calendar: gregorian)
                )
            }
        }
    }

    private func calendar(_ identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: identifier))
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, in calendar: Calendar) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
