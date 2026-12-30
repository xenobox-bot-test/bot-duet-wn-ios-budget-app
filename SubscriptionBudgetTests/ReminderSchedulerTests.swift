import XCTest
@testable import SubscriptionBudget

private actor FakeReminderCenter: ReminderCenter {
    private var allowed: Bool
    private(set) var pending: [String: PaymentReminder] = [:]
    private(set) var foreign = ["other-app-reminder"]

    init(allowed: Bool) {
        self.allowed = allowed
    }

    func setAllowed(_ allowed: Bool) {
        self.allowed = allowed
    }

    func requestAuthorization() async -> Bool { allowed }

    func isAuthorized() async -> Bool { allowed }

    func pendingIdentifiers() async -> [String] {
        foreign + pending.keys
    }

    func remove(_ identifiers: [String]) async {
        identifiers.forEach { pending[$0] = nil }
        foreign.removeAll(where: identifiers.contains)
    }

    func add(_ reminder: PaymentReminder, calendar: Calendar) async throws {
        await Task.yield()
        pending[reminder.identifier] = reminder
    }

    func add(_ reminder: DailyReminder) async throws {}
    func add(_ reminder: MonthlyReminder) async throws {}
}

@MainActor
final class ReminderSchedulerTests: XCTestCase {
    private let scheduler = ReminderScheduler()

    func testReplacingRemovesOldRemindersAndKeepsOthers() async {
        let center = FakeReminderCenter(allowed: true)
        await schedule(["a", "b"], in: center)
        await schedule(["b", "c"], in: center)

        let pending = await center.pending
        let foreign = await center.foreign
        XCTAssertEqual(Set(pending.keys), ["payment-b", "payment-c"])
        XCTAssertEqual(foreign, ["other-app-reminder"])
    }

    func testReplacingUpdatesTheTextOfTheSameReminder() async {
        let center = FakeReminderCenter(allowed: true)
        await schedule(["a"], title: "Music", in: center)
        await schedule(["a"], title: "Radio", in: center)
        let pending = await center.pending
        XCTAssertEqual(pending.values.map(\.title), ["Radio"])
    }

    func testNothingIsScheduledWithoutPermission() async {
        let center = FakeReminderCenter(allowed: false)
        await schedule(["a"], in: center)
        var pending = await center.pending
        XCTAssertTrue(pending.isEmpty)

        await center.setAllowed(true)
        await schedule(["a"], in: center)
        await center.setAllowed(false)
        await schedule(["a"], in: center)
        pending = await center.pending
        XCTAssertTrue(pending.isEmpty)
    }

    func testLastOfManyQuickChangesWins() async {
        let center = FakeReminderCenter(allowed: true)
        var last: Task<Void, Never>?
        for index in 0..<20 {
            last = scheduler.replaceAll(
                with: (0...index).map { reminder("\(index)-\($0)") }, in: center, calendar: .current
            )
        }
        last = scheduler.replaceAll(with: [reminder("final")], in: center, calendar: .current)
        await last?.value
        let pending = await center.pending
        XCTAssertEqual(Set(pending.keys), ["payment-final"])
    }

    private func schedule(
        _ names: [String],
        title: String = "Music",
        in center: FakeReminderCenter
    ) async {
        await scheduler.replaceAll(
            with: names.map { reminder($0, title: title) }, in: center, calendar: .current
        ).value
    }

    private func reminder(_ name: String, title: String = "Music") -> PaymentReminder {
        PaymentReminder(
            identifier: PaymentReminder.identifierPrefix + name,
            title: title,
            body: "",
            fireAt: .now
        )
    }
}
