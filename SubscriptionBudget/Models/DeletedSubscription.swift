import Foundation

struct DeletedSubscription: Codable, Equatable, Sendable {
    let id: UUID
    let name: String
    let amountMinorUnits: Int
    let currencyCode: String
    let billingCycleCode: String
    let startedAt: Date
    let nextRenewalAt: Date
    let categoryCode: String
    let isActive: Bool
    let pausedAt: Date?
    let pauses: [PausePeriod]
    let pastTerms: [PastTerms]
    let pastCategories: [PastCategory]
    let timeZoneIdentifier: String?
    let reminderDaysBefore: Int?
    let note: String

    init(_ subscription: RecurringSubscription) {
        id = subscription.id
        name = subscription.name
        amountMinorUnits = subscription.amountMinorUnits
        currencyCode = subscription.currencyCode
        billingCycleCode = subscription.billingCycleCode
        startedAt = subscription.startedAt
        nextRenewalAt = subscription.nextRenewalAt
        categoryCode = subscription.categoryCode
        isActive = subscription.isActive
        pausedAt = subscription.pausedAt
        pauses = subscription.pauses
        pastTerms = subscription.pastTerms
        pastCategories = subscription.pastCategories
        timeZoneIdentifier = subscription.timeZoneIdentifier
        reminderDaysBefore = subscription.reminderDaysBefore
        note = subscription.note
    }

    func subscription() -> RecurringSubscription {
        let subscription = RecurringSubscription(
            id: id,
            name: name,
            money: Money(minorUnits: amountMinorUnits, currency: .krw),
            billingCycle: .monthly,
            startedAt: startedAt,
            nextRenewalAt: nextRenewalAt,
            isActive: isActive,
            pausedAt: pausedAt
        )
        subscription.currencyCode = currencyCode
        subscription.billingCycleCode = billingCycleCode
        subscription.categoryCode = categoryCode
        subscription.pauses = pauses
        subscription.pastTerms = pastTerms
        subscription.pastCategories = pastCategories
        subscription.timeZoneIdentifier = timeZoneIdentifier
        subscription.reminderDaysBefore = reminderDaysBefore
        subscription.note = note
        return subscription
    }
}
