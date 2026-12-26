import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class AppLock {
    static let key = "appLockEnabled"

    private(set) var isEnabled: Bool
    private(set) var isLocked: Bool
    private(set) var isInactive = false

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let authenticator: any OwnerAuthenticator
    @ObservationIgnored private var asksOnActivation = true
    @ObservationIgnored private var isAsking = false

    init(defaults: UserDefaults, authenticator: any OwnerAuthenticator) {
        self.defaults = defaults
        self.authenticator = authenticator
        let isEnabled = defaults.bool(forKey: Self.key)
        self.isEnabled = isEnabled
        isLocked = isEnabled
    }

    static func make() -> AppLock {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if let store = environment["UITEST_STORE"], let defaults = UserDefaults(suiteName: store) {
            let result: OwnerCheck = environment["UITEST_OWNER_CHECK_FAILS"] == nil ? .passed : .failed
            return AppLock(defaults: defaults, authenticator: UITestOwnerAuthenticator(result: result))
        }
        #endif
        return AppLock(defaults: .standard, authenticator: SystemOwnerAuthenticator())
    }

    var hidesRecords: Bool {
        isEnabled && (isLocked || isInactive)
    }

    func setEnabled(_ enabled: Bool) async -> OwnerCheck {
        let result = await ask("앱 잠금을 바꾸려면 본인인지 확인해야 해요")
        if result == .passed { save(enabled) }
        return result
    }

    func unlock() async {
        guard isLocked else { return }
        switch await ask("가계부를 열려면 본인인지 확인해야 해요") {
        case .passed:
            isLocked = false
        case .noPasscode:
            isLocked = false
            save(false)
        case .failed:
            break
        }
    }

    func change(to phase: ScenePhase) async {
        isInactive = phase != .active
        if phase == .background, isEnabled {
            isLocked = true
            asksOnActivation = true
        }
        if phase == .active, isLocked, asksOnActivation {
            asksOnActivation = false
            await unlock()
        }
    }

    private func ask(_ reason: String) async -> OwnerCheck {
        guard !isAsking else { return .failed }
        isAsking = true
        defer { isAsking = false }
        return await authenticator.check(reason: reason)
    }

    private func save(_ enabled: Bool) {
        isEnabled = enabled
        defaults.set(enabled, forKey: Self.key)
    }
}
