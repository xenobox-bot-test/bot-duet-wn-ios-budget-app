import UserNotifications
import XCTest
@testable import SubscriptionBudget

private actor FakeCenter: ReminderCenter {
    private let allowed: Bool
    private(set) var isPending = false

    init(allowed: Bool) {
        self.allowed = allowed
    }

    func requestAuthorization() async -> Bool { allowed }
    func isAuthorized() async -> Bool { allowed }
    func pendingIdentifiers() async -> [String] { [] }

    func remove(_ identifiers: [String]) async {
        if identifiers.contains(MonthlyReminder.identifier) { isPending = false }
    }

    func add(_ reminder: PaymentReminder, calendar: Calendar) async throws {}
    func add(_ reminder: DailyReminder) async throws {}

    func add(_ reminder: MonthlyReminder) async throws {
        await Task.yield()
        isPending = true
    }
}

@MainActor
final class SummaryReminderTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suite = ""

    override func setUpWithError() throws {
        suite = UUID().uuidString
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    func testReminderStaysOnUntilItIsTurnedOff() async {
        let center = FakeCenter(allowed: true)
        let reminder = SummaryReminder(defaults: defaults, center: center)
        XCTAssertFalse(reminder.isOn)

        let isOn = await reminder.turnOn()
        let added = await center.isPending
        XCTAssertTrue(isOn)
        XCTAssertTrue(added)

        let restored = FakeCenter(allowed: true)
        await SummaryReminder(defaults: defaults, center: restored).renew()
        let renewed = await restored.isPending
        XCTAssertTrue(renewed)

        await reminder.turnOff()
        let left = await center.isPending
        XCTAssertFalse(left)
        XCTAssertFalse(SummaryReminder(defaults: defaults, center: center).isOn)
    }

    func testTurningOffRightAfterTurningOnLeavesNothing() async {
        let center = FakeCenter(allowed: true)
        let reminder = SummaryReminder(defaults: defaults, center: center)
        let first = Task { await reminder.turnOn() }
        while !reminder.isOn { await Task.yield() }
        await reminder.turnOff()
        _ = await first.value
        let left = await center.isPending
        XCTAssertFalse(left)
        XCTAssertFalse(reminder.isOn)
    }

    func testReminderStaysOffWithoutPermission() async {
        let center = FakeCenter(allowed: false)
        let reminder = SummaryReminder(defaults: defaults, center: center)
        let isOn = await reminder.turnOn()
        let added = await center.isPending
        XCTAssertFalse(isOn)
        XCTAssertFalse(reminder.isOn)
        XCTAssertFalse(added)
    }

    func testSystemRequestRepeatsOnTheFirstOfEveryMonth() throws {
        let request = SystemReminderCenter.request(MonthlyReminder())
        let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
        XCTAssertTrue(trigger.repeats)
        XCTAssertEqual(trigger.dateComponents, DateComponents(day: 1, hour: 9, minute: 0))
        XCTAssertFalse(request.identifier.hasPrefix(PaymentReminder.identifierPrefix))
    }
}
