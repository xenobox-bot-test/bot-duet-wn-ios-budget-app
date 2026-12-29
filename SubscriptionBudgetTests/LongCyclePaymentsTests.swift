import XCTest
@testable import SubscriptionBudget

@MainActor
final class LongCyclePaymentsTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testOnlyLongCyclesOfTheNextThreeMonthsAreListed() throws {
        let found = try longCycles(
            [
                subscription("매월", .monthly, renewal: date(2027, 1, 5)),
                subscription("이번 달", .yearly, renewal: date(2026, 12, 30)),
                subscription("석 달 뒤 말일", .yearly, renewal: date(2027, 3, 31)),
                subscription("넉 달 뒤", .halfYearly, renewal: date(2027, 4, 1)),
                subscription("분기", .quarterly, renewal: date(2026, 11, 30)),
                subscription("새해", .halfYearly, renewal: date(2027, 1, 1))
            ],
            after: date(2026, 12, 29).addingTimeInterval(23 * 3_600)
        )
        XCTAssertEqual(found.payments.map(\.payment.name), ["새해", "분기", "석 달 뒤 말일"])
        XCTAssertEqual(
            found.payments.map(\.payment.date),
            [try date(2027, 1, 1), try date(2027, 2, 28), try date(2027, 3, 31)]
        )
        XCTAssertEqual(found.payments.map(\.distance.days), [3, 61, 92])
        XCTAssertEqual(found.payments.map(\.cycle), [.halfYearly, .quarterly, .yearly])
        XCTAssertEqual(try found.totalsByCurrency(), [Money(minorUnits: 3_000, currency: .krw)])
    }

    func testQuarterlyPaymentIsListedOnce() throws {
        let quarterly = try subscription("분기", .quarterly, renewal: date(2026, 12, 29))
        let found = try longCycles([quarterly], after: date(2026, 12, 29))
        XCTAssertEqual(found.payments.map(\.payment.date), [try date(2027, 3, 29)])
    }

    func testNewPriceAndPauseAreFollowed() throws {
        let yearly = try subscription("Cloud", .yearly, renewal: date(2027, 2, 10))
        yearly.setTerms(
            money: Money(minorUnits: 99_000, currency: .krw),
            billingCycle: .yearly,
            nextRenewalAt: yearly.nextRenewalAt,
            at: try date(2026, 12, 29),
            calendar: calendar,
            rewritingHistory: false
        )
        XCTAssertEqual(
            try longCycles([yearly], after: date(2026, 12, 29)).payments.map(\.payment.money),
            [Money(minorUnits: 99_000, currency: .krw)]
        )
        yearly.setActive(false, at: try date(2026, 12, 29))
        XCTAssertEqual(try longCycles([yearly], after: date(2026, 12, 29)).payments, [])
    }

    private func longCycles(
        _ subscriptions: [RecurringSubscription],
        after day: Date
    ) throws -> LongCyclePayments {
        LongCyclePayments(
            subscriptions: try subscriptions.map { try $0.planned(in: calendar) },
            after: day,
            calendar: calendar
        )
    }

    private func subscription(
        _ name: String,
        _ cycle: BillingCycle,
        renewal: Date
    ) throws -> RecurringSubscription {
        RecurringSubscription(
            name: name,
            money: Money(minorUnits: 1_000, currency: .krw),
            billingCycle: cycle,
            startedAt: try XCTUnwrap(calendar.date(byAdding: .year, value: -1, to: renewal)),
            nextRenewalAt: renewal,
            timeZone: calendar.timeZone
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
