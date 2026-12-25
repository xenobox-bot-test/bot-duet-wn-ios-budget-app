#if DEBUG
import Foundation
import SwiftData

enum UITestSeed {
    static func apply(to container: ModelContainer) throws {
        guard
            let value = ProcessInfo.processInfo.environment["UITEST_SUBSCRIPTION_MONTHS_AGO"],
            let months = Int(value),
            let startedAt = Calendar.current.date(byAdding: .month, value: -months, to: .now)
        else { return }
        let context = ModelContext(container)
        context.insert(
            RecurringSubscription(
                name: "Music",
                money: Money(minorUnits: 10_900, currency: .krw),
                billingCycle: .monthly,
                startedAt: startedAt,
                nextRenewalAt: .now
            )
        )
        try context.save()
    }
}
#endif
