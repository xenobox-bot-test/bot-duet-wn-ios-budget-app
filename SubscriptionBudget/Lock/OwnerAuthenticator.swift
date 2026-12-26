import Foundation
import LocalAuthentication

enum OwnerCheck: Equatable, Sendable {
    case passed
    case failed
    case noPasscode
}

protocol OwnerAuthenticator: Sendable {
    func check(reason: String) async -> OwnerCheck
}

struct SystemOwnerAuthenticator: OwnerAuthenticator {
    func check(reason: String) async -> OwnerCheck {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return error?.code == LAError.Code.passcodeNotSet.rawValue ? .noPasscode : .failed
        }
        let passed = try? await context.evaluatePolicy(
            .deviceOwnerAuthentication, localizedReason: reason
        )
        return passed == true ? .passed : .failed
    }
}

#if DEBUG
struct UITestOwnerAuthenticator: OwnerAuthenticator {
    let result: OwnerCheck

    func check(reason: String) async -> OwnerCheck { result }
}
#endif
