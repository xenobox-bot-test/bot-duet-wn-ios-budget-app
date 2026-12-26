import XCTest
@testable import SubscriptionBudget

@MainActor
final class AppLockTests: XCTestCase {
    private final class Owner: OwnerAuthenticator, @unchecked Sendable {
        var result = OwnerCheck.passed
        var checks = 0

        func check(reason: String) async -> OwnerCheck {
            checks += 1
            return result
        }
    }

    private var defaults: UserDefaults!
    private var suite = ""
    private var owner: Owner!

    override func setUpWithError() throws {
        suite = UUID().uuidString
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        owner = Owner()
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    func testLockIsOffUntilTheOwnerTurnsItOn() async {
        let lock = lock()
        XCTAssertFalse(lock.hidesRecords)
        await lock.change(to: .background)
        XCTAssertFalse(lock.hidesRecords)
        await lock.change(to: .active)
        XCTAssertEqual(owner.checks, 0)

        owner.result = .failed
        let failed = await lock.setEnabled(true)
        XCTAssertEqual(failed, .failed)
        XCTAssertFalse(self.lock().isEnabled)

        owner.result = .passed
        let passed = await lock.setEnabled(true)
        XCTAssertEqual(passed, .passed)
        XCTAssertFalse(lock.hidesRecords)
        XCTAssertTrue(self.lock().hidesRecords)
    }

    func testLeavingTheAppLocksItAndComingBackAsksOnce() async {
        let lock = lock()
        _ = await lock.setEnabled(true)
        owner.checks = 0

        await lock.change(to: .inactive)
        XCTAssertTrue(lock.hidesRecords)
        XCTAssertFalse(lock.isLocked)
        await lock.change(to: .active)
        XCTAssertFalse(lock.hidesRecords)
        XCTAssertEqual(owner.checks, 0)

        owner.result = .failed
        await lock.change(to: .background)
        XCTAssertTrue(lock.isLocked)
        await lock.change(to: .active)
        await lock.change(to: .inactive)
        await lock.change(to: .active)
        XCTAssertTrue(lock.hidesRecords)
        XCTAssertEqual(owner.checks, 1)

        owner.result = .passed
        await lock.unlock()
        XCTAssertFalse(lock.hidesRecords)
        await lock.unlock()
        XCTAssertEqual(owner.checks, 2)
    }

    func testOnlyTheOwnerCanTurnTheLockOff() async {
        let lock = lock()
        _ = await lock.setEnabled(true)
        owner.result = .failed
        _ = await lock.setEnabled(false)
        XCTAssertTrue(lock.isEnabled)
        owner.result = .passed
        _ = await lock.setEnabled(false)
        XCTAssertFalse(self.lock().isEnabled)
    }

    func testRemovedPasscodeDoesNotShutTheOwnerOut() async {
        _ = await lock().setEnabled(true)
        owner.result = .noPasscode
        let reopened = lock()
        XCTAssertTrue(reopened.isLocked)
        await reopened.change(to: .active)
        XCTAssertFalse(reopened.hidesRecords)
        XCTAssertFalse(lock().isEnabled)

        let refused = await reopened.setEnabled(true)
        XCTAssertEqual(refused, .noPasscode)
        XCTAssertFalse(reopened.isEnabled)
    }

    private func lock() -> AppLock {
        AppLock(defaults: defaults, authenticator: owner)
    }
}
