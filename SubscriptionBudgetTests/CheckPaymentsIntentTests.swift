import SwiftData
import XCTest
@testable import SubscriptionBudget

@MainActor
final class CheckPaymentsIntentTests: XCTestCase {
    private var container: ModelContainer!
    private var calendar: Calendar!
    private let locale = Locale(identifier: "ko_KR")

    override func setUpWithError() throws {
        container = try AppStore.openInMemory()
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
    }

    func testAnswerCoversTheNextSevenDaysAcrossTheMonth() throws {
        XCTAssertEqual(try answer(), "7일 안에 낼 구독료가 없어요.")
        try add("Late", 9_000, on: day(2027, 1, 5))
        XCTAssertEqual(try answer(), "7일 안에 낼 구독료가 없어요.")
        try add("Music", 10_900, on: day(2026, 12, 30))
        XCTAssertEqual(try answer(), "내일 Music ₩10,900 나가요.")
        try add("Video", 17_000, on: day(2027, 1, 4))
        XCTAssertEqual(
            try answer(),
            "7일 안에 구독료 2건, 모두 ₩27,900 나가요. 내일 Music ₩10,900, 6일 뒤 Video ₩17,000."
        )
    }

    func testOnlyTheFirstThreePaymentsAreRead() throws {
        for (offset, name) in ["A", "B", "C", "D", "E"].enumerated() {
            try add(name, 1_000, on: day(2026, 12, 29).addingTimeInterval(Double(offset) * 86_400))
        }
        XCTAssertEqual(
            try answer(),
            "7일 안에 구독료 5건, 모두 ₩5,000 나가요. 오늘 A ₩1,000, 내일 B ₩1,000, 2일 뒤 C ₩1,000. "
                + "그 밖에 2건이 더 있어요."
        )
    }

    private func answer() throws -> String {
        try CheckPaymentsIntent().answer(
            from: container.mainContext, at: day(2026, 12, 29), calendar: calendar, locale: locale
        )
    }

    private func add(_ name: String, _ amount: Int, on start: Date) throws {
        container.mainContext.insert(
            RecurringSubscription(
                name: name,
                money: Money(minorUnits: amount, currency: .krw),
                billingCycle: .monthly,
                startedAt: start,
                nextRenewalAt: start,
                timeZone: calendar.timeZone
            )
        )
        try container.mainContext.save()
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }
}
