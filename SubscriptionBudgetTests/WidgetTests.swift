import SwiftUI
import XCTest
@testable import SubscriptionBudget

@MainActor
final class WidgetTests: XCTestCase {
    private let locale = Locale(identifier: "ko_KR")

    func testTheSnapshotHoldsTheMonthAndTheNextPayments() throws {
        let snapshot = try makeSnapshot(isHidden: false)
        let content = try XCTUnwrap(snapshot.content)
        XCTAssertEqual(content.total, "₩40,900")
        XCTAssertEqual(content.budget, "예산 ₩59,100 남음")
        XCTAssertEqual(content.payments.map(\.name), ["음악", "음악"])
        XCTAssertEqual(content.payments.map(\.amount), ["₩10,900", "₩10,900"])
    }

    func testNothingIsWrittenForTheWidgetWhileTheAppIsLocked() throws {
        let snapshot = try makeSnapshot(isHidden: true)
        XCTAssertNil(snapshot.content)
        XCTAssertEqual(WidgetState(snapshot: snapshot, at: try date(12, 10), calendar: calendar), .hidden)
        XCTAssertEqual(WidgetState(snapshot: nil, at: .now, calendar: calendar), .empty)
    }

    func testTheSnapshotIsReadBackAsItWasSaved() throws {
        let name = "WidgetTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertNil(WidgetSnapshot(savedIn: defaults))
        let shown = try makeSnapshot(isHidden: false)
        shown.save(in: defaults)
        XCTAssertEqual(WidgetSnapshot(savedIn: defaults), shown)
        let hidden = try makeSnapshot(isHidden: true)
        hidden.save(in: defaults)
        XCTAssertEqual(WidgetSnapshot(savedIn: defaults), hidden)
    }

    func testDaysPassWithoutOpeningTheApp() throws {
        let snapshot = try makeSnapshot(isHidden: false)
        XCTAssertEqual(
            WidgetState(snapshot: snapshot, at: try date(12, 14), calendar: calendar),
            .shown(total: "₩40,900", budget: "예산 ₩59,100 남음", payments: [upcoming("내일"), upcoming("32일 뒤")])
        )
        XCTAssertEqual(
            WidgetState(snapshot: snapshot, at: try date(12, 16), calendar: calendar),
            .shown(total: "₩40,900", budget: "예산 ₩59,100 남음", payments: [upcoming("30일 뒤")])
        )
        XCTAssertEqual(
            WidgetState(snapshot: snapshot, at: try date(1, 1, year: 2027), calendar: calendar),
            .shown(total: nil, budget: nil, payments: [upcoming("14일 뒤")])
        )
    }

    func testTheLockScreenLeadsWithTheBudgetThatIsLeft() throws {
        let snapshot = try makeSnapshot(isHidden: false)
        let state = WidgetState(snapshot: snapshot, at: try date(12, 14), calendar: calendar)
        XCTAssertEqual(state.lockScreenLines, ["예산 ₩59,100 남음", "이번 달 ₩40,900", "내일 음악 ₩10,900"])
        let withoutBudget = WidgetState.shown(total: "₩40,900", budget: nil, payments: [])
        XCTAssertEqual(withoutBudget.lockScreenLines, ["이번 달 ₩40,900"])
        let nextYear = WidgetState(snapshot: snapshot, at: try date(1, 1, year: 2027), calendar: calendar)
        XCTAssertEqual(nextYear.lockScreenLines, ["앱을 열면 새로 보여요"])
    }

    func testTheLockScreenShowsNoAmountsWhileTheAppIsLocked() throws {
        let hidden = WidgetState(snapshot: try makeSnapshot(isHidden: true), at: .now, calendar: calendar)
        for state in [hidden, .empty] {
            XCTAssertFalse(state.showsAmounts)
            XCTAssertEqual(state.lockScreenLines.count, 1)
            XCTAssertFalse(state.lockScreenLines.joined().contains("₩"))
        }
    }

    func testTheWidgetChangesAtMidnight() throws {
        let dates = WidgetState.changeDates(after: try date(12, 10), calendar: calendar)
        XCTAssertEqual(dates.count, 8)
        XCTAssertEqual(dates.first, try date(12, 10))
        XCTAssertEqual(dates[1], calendar.startOfDay(for: try date(12, 11)))
    }

    func testTheWidgetIsInstalledWithTheAppAndDrawsEveryState() throws {
        let folder = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let widget = try XCTUnwrap(Bundle(url: folder.appending(path: "SubscriptionBudgetWidget.appex")))
        let point = widget.object(forInfoDictionaryKey: "NSExtension") as? [String: Any]
        XCTAssertEqual(point?["NSExtensionPointIdentifier"] as? String, "com.apple.widgetkit-extension")
        let states: [(String, WidgetState)] = [
            ("empty", .empty),
            ("hidden", .hidden),
            ("shown", WidgetState(snapshot: try makeSnapshot(isHidden: false), at: try date(12, 10), calendar: calendar))
        ]
        for (name, state) in states {
            for isWide in [false, true] {
                let view = MonthWidgetView(state: state, isWide: isWide)
                    .padding(16)
                    .frame(width: isWide ? 338 : 158, height: 158)
                    .background(Color.white)
                try attach(view, named: "widget \(name) \(isWide ? "wide" : "small")")
            }
            try attach(
                LockScreenMonthView(state: state, isInline: false)
                    .frame(width: 172, height: 76)
                    .background(Color.white),
                named: "lock screen \(name)"
            )
        }
    }

    private func attach(_ view: some View, named name: String) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let attachment = XCTAttachment(image: try XCTUnwrap(renderer.uiImage))
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func upcoming(_ distance: String) -> WidgetState.Upcoming {
        WidgetState.Upcoming(name: "음악", amount: "₩10,900", distance: distance)
    }

    private func makeSnapshot(isHidden: Bool) throws -> WidgetSnapshot {
        let start = try date(11, 15)
        return try WidgetSnapshot(
            expenses: [
                Expense(
                    title: "점심",
                    money: Money(minorUnits: 30_000, currency: .krw),
                    spentAt: try date(12, 3),
                    category: .food,
                    timeZone: calendar.timeZone
                )
            ],
            subscriptions: [
                RecurringSubscription(
                    name: "음악",
                    money: Money(minorUnits: 10_900, currency: .krw),
                    billingCycle: .monthly,
                    startedAt: start,
                    nextRenewalAt: try date(12, 15),
                    timeZone: calendar.timeZone
                )
            ],
            budgets: [CategoryBudget(scope: .total, limit: Money(minorUnits: 100_000, currency: .krw))],
            isHidden: isHidden,
            at: try date(12, 10),
            calendar: calendar,
            locale: locale
        )
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .gmt
        return calendar
    }

    private func date(_ month: Int, _ day: Int, year: Int = 2026) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 9)))
    }
}
