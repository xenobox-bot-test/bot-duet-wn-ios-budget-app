import XCTest
@testable import SubscriptionBudget

@MainActor
final class UpcomingPaymentsTests: XCTestCase {
    private var calendar: Calendar!

    override func setUpWithError() throws {
        calendar = try calendar(in: "Asia/Seoul")
    }

    func testSevenDaysIncludeTodayAndCrossTheYear() throws {
        let upcoming = try upcoming(
            [
                subscription("어제", day: 24),
                subscription("오늘", day: 25),
                subscription("말일", day: 31),
                subscription("여드레 뒤", day: 1)
            ],
            from: date(2026, 12, 25).addingTimeInterval(23 * 3_600)
        )
        XCTAssertEqual(upcoming.payments.map(\.name), ["오늘", "말일"])
        XCTAssertEqual(upcoming.payments.map { upcoming.daysUntil($0, calendar: calendar) }, [0, 6])
        XCTAssertEqual(upcoming.lastDay, try date(2026, 12, 31))

        let nextYear = try self.upcoming([subscription("새해", day: 1)], from: date(2026, 12, 28))
        XCTAssertEqual(nextYear.payments.map(\.date), [try date(2027, 1, 1)])
        XCTAssertEqual(nextYear.payments.map { nextYear.daysUntil($0, calendar: calendar) }, [4])
    }

    func testMonthEndPaymentIsFoundInFebruary() throws {
        let upcoming = try upcoming([subscription("Rent", day: 31)], from: date(2027, 2, 24))
        XCTAssertEqual(upcoming.payments.map(\.date), [try date(2027, 2, 28)])
    }

    func testPausedAndYearlySubscriptions() throws {
        let paused = try subscription("Paused", day: 27)
        paused.setActive(false, at: try date(2026, 12, 20))
        let yearly = try subscription("Yearly", day: 27, cycle: .yearly)
        XCTAssertEqual(
            try upcoming([paused, yearly], from: date(2026, 12, 25)).payments.map(\.name), []
        )
        XCTAssertEqual(
            try upcoming([yearly], from: date(2027, 10, 25)).payments.map(\.name), ["Yearly"]
        )
    }

    func testPaymentOpensItsOwnSubscription() throws {
        let subscriptions = try [subscription("Music", day: 26), subscription("Music", day: 27)]
        let payments = try upcoming(subscriptions, from: date(2026, 12, 25)).payments
        let locale = Locale(identifier: "ko_KR")
        for (payment, subscription) in zip(payments, subscriptions) {
            let editor = try XCTUnwrap(
                SubscriptionEditor(
                    paying: payment, among: subscriptions, calendar: calendar, locale: locale
                )
            )
            XCTAssertEqual(editor.id, subscription.id)
            XCTAssertEqual(editor.draft.nextRenewalAt, subscription.nextRenewalAt)
        }
        XCTAssertEqual(payments.count, 2)
        XCTAssertNil(
            SubscriptionEditor(paying: payments[0], among: [], calendar: calendar, locale: locale)
        )
    }

    func testCurrenciesAreTotalledApart() throws {
        let upcoming = try upcoming(
            [
                subscription("A", day: 26, money: Money(minorUnits: 10_900, currency: .krw)),
                subscription("B", day: 27, money: Money(minorUnits: 799, currency: .usd)),
                subscription("C", day: 28, money: Money(minorUnits: 100, currency: .krw))
            ],
            from: date(2026, 12, 25)
        )
        XCTAssertEqual(
            try upcoming.totalsByCurrency(),
            [Money(minorUnits: 11_000, currency: .krw), Money(minorUnits: 799, currency: .usd)]
        )
    }

    func testDaysCountAcrossAClockChange() throws {
        calendar = try calendar(in: "America/Los_Angeles")
        let upcoming = try upcoming([subscription("Rent", day: 14)], from: date(2027, 3, 12))
        XCTAssertEqual(upcoming.payments.map { upcoming.daysUntil($0, calendar: calendar) }, [2])
    }

    private func upcoming(
        _ subscriptions: [RecurringSubscription],
        from day: Date
    ) throws -> UpcomingPayments {
        UpcomingPayments(
            subscriptions: try subscriptions.filter(\.hasPayments).map { try $0.planned(in: calendar) },
            from: day,
            calendar: calendar
        )
    }

    private func subscription(
        _ name: String,
        day: Int,
        cycle: BillingCycle = .monthly,
        money: Money = Money(minorUnits: 1_000, currency: .krw)
    ) throws -> RecurringSubscription {
        let start = try date(2026, 10, day)
        return RecurringSubscription(
            name: name,
            money: money,
            billingCycle: cycle,
            startedAt: start,
            nextRenewalAt: start,
            timeZone: calendar.timeZone
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    private func calendar(in identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: identifier))
        return calendar
    }
}
