import XCTest
@testable import SubscriptionBudget

@MainActor
final class PaymentCalendarTests: XCTestCase {
    private var calendar = Calendar(identifier: .gregorian)
    private let korean = Locale(identifier: "ko_KR")

    override func setUpWithError() throws {
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testOneYearOfPaymentsStartsToday() throws {
        let payments = try paymentCalendar(
            [subscription("Music", .monthly, 27), subscription("Cloud", .yearly, 26)],
            today: date(2026, 12, 27).addingTimeInterval(20 * 3_600)
        ).payments
        XCTAssertEqual(payments.filter { $0.name == "Music" }.count, 12)
        XCTAssertEqual(payments.first?.date, try date(2026, 12, 27))
        XCTAssertEqual(payments.last?.date, try date(2027, 11, 27))
        XCTAssertEqual(payments.filter { $0.name == "Cloud" }.map(\.date), [try date(2027, 10, 26)])
    }

    func testMonthEndPaymentsStayOnTheLastDay() throws {
        let text = try paymentCalendar([subscription("Rent", .monthly, 31)], today: date(2027, 2, 1))
            .text(writtenAt: date(2027, 2, 1), calendar: calendar, locale: korean)
        XCTAssertTrue(text.contains("DTSTART;VALUE=DATE:20270228\r\nDTEND;VALUE=DATE:20270301\r\n"))
        XCTAssertTrue(text.contains("DTSTART;VALUE=DATE:20270331\r\nDTEND;VALUE=DATE:20270401\r\n"))
    }

    func testTextIsAWholeCalendarWithStableEvents() throws {
        let music = try subscription("음악, 가족; 요금\\제", .yearly, 27)
        let text = try paymentCalendar([music], today: date(2026, 10, 1))
            .text(writtenAt: date(2026, 10, 1), calendar: calendar, locale: korean)
        XCTAssertEqual(
            text,
            [
                "BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//SubscriptionBudget//KO",
                "BEGIN:VEVENT",
                "UID:\(music.id.uuidString)-20261027@subscription-budget",
                "DTSTAMP:20260930T150000Z",
                "DTSTART;VALUE=DATE:20261027",
                "DTEND;VALUE=DATE:20261028",
                "SUMMARY:음악\\, 가족\\; 요금\\\\제 ₩10\\,900",
                "TRANSP:TRANSPARENT",
                "END:VEVENT",
                "END:VCALENDAR", ""
            ].joined(separator: "\r\n")
        )
    }

    func testLongLinesAreFoldedBetweenCharacters() {
        let line = "SUMMARY:" + String(repeating: "가", count: 60)
        let folded = PaymentCalendar.folded(line)
        let parts = folded.components(separatedBy: "\r\n")
        XCTAssertGreaterThan(parts.count, 1)
        XCTAssertTrue(parts.allSatisfy { $0.utf8.count <= 75 })
        XCTAssertEqual(folded.replacingOccurrences(of: "\r\n ", with: ""), line)
        XCTAssertEqual(PaymentCalendar.folded("SUMMARY:x"), "SUMMARY:x")
    }

    func testFileIsACalendarFile() {
        XCTAssertEqual(PaymentCalendarFile.contentType.preferredFilenameExtension, "ics")
    }

    private func paymentCalendar(
        _ subscriptions: [RecurringSubscription], today: Date
    ) throws -> PaymentCalendar {
        PaymentCalendar(
            subscriptions: try subscriptions.map { try $0.planned(in: calendar) },
            from: today,
            calendar: calendar
        )
    }

    private func subscription(
        _ name: String, _ cycle: BillingCycle, _ day: Int
    ) throws -> RecurringSubscription {
        let start = try date(2026, 10, day)
        return RecurringSubscription(
            name: name,
            money: Money(minorUnits: 10_900, currency: .krw),
            billingCycle: cycle,
            startedAt: start,
            nextRenewalAt: start,
            timeZone: calendar.timeZone
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}
