import UserNotifications
import XCTest
@testable import SubscriptionBudget

private actor FakeCenter: ReminderCenter {
    private let allowed: Bool
    private(set) var daily: DailyReminder?

    init(allowed: Bool) {
        self.allowed = allowed
    }

    func requestAuthorization() async -> Bool { allowed }
    func isAuthorized() async -> Bool { allowed }
    func pendingIdentifiers() async -> [String] { [] }

    func remove(_ identifiers: [String]) async {
        if identifiers.contains(DailyReminder.identifier) { daily = nil }
    }

    func add(_ reminder: PaymentReminder, calendar: Calendar) async throws {}
    func add(_ reminder: MonthlyReminder) async throws {}

    func add(_ reminder: DailyReminder) async throws {
        await Task.yield()
        daily = reminder
    }
}

@MainActor
final class RecordReminderTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suite = ""

    override func setUpWithError() throws {
        suite = UUID().uuidString
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    func testReminderStaysOnAtTheChosenTime() async {
        let center = FakeCenter(allowed: true)
        let reminder = RecordReminder(defaults: defaults, center: center)
        XCTAssertNil(reminder.daily)

        let isOn = await reminder.turnOn()
        XCTAssertTrue(isOn)
        XCTAssertEqual(reminder.daily, DailyReminder(minutes: 21 * 60))

        for minutes in 0..<30 {
            reminder.change(to: minutes)
        }
        await reminder.change(to: 22 * 60 + 5).value
        let pending = await center.daily
        XCTAssertEqual(pending?.hour, 22)
        XCTAssertEqual(pending?.minute, 5)
        XCTAssertEqual(RecordReminder(defaults: defaults, center: center).daily, pending)

        let restored = FakeCenter(allowed: true)
        await RecordReminder(defaults: defaults, center: restored).renew()
        let renewed = await restored.daily
        XCTAssertEqual(renewed, pending)

        await reminder.turnOff()
        let removed = await center.daily
        XCTAssertNil(removed)
        XCTAssertNil(RecordReminder(defaults: defaults, center: center).daily)
    }

    func testReminderStaysOffWithoutPermission() async {
        let center = FakeCenter(allowed: false)
        let reminder = RecordReminder(defaults: defaults, center: center)
        let isOn = await reminder.turnOn()
        let pending = await center.daily
        XCTAssertFalse(isOn)
        XCTAssertNil(reminder.daily)
        XCTAssertNil(pending)
    }

    func testBrokenSettingTurnsTheReminderOff() {
        defaults.set(24 * 60, forKey: RecordReminder.key)
        XCTAssertNil(RecordReminder(defaults: defaults, center: FakeCenter(allowed: true)).daily)
    }

    func testSystemRequestRepeatsEveryDay() throws {
        let request = SystemReminderCenter.request(DailyReminder(minutes: 21 * 60 + 30))
        let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
        XCTAssertTrue(trigger.repeats)
        XCTAssertEqual(trigger.dateComponents, DateComponents(hour: 21, minute: 30))
        XCTAssertFalse(request.identifier.hasPrefix(PaymentReminder.identifierPrefix))
    }
}
