import Foundation
import SwiftData

@MainActor
struct SubscriptionStore {
    let context: ModelContext

    @discardableResult
    func add(_ values: ValidSubscription) throws -> RecurringSubscription {
        let subscription = RecurringSubscription(
            name: values.name,
            money: values.money,
            billingCycle: values.billingCycle,
            startedAt: values.startedAt,
            nextRenewalAt: values.nextRenewalAt,
            category: values.category,
            isActive: values.isActive
        )
        context.insert(subscription)
        try saveOrRollback()
        return subscription
    }

    func update(_ subscription: RecurringSubscription, with values: ValidSubscription) throws {
        subscription.name = values.name
        subscription.amountMinorUnits = values.money.minorUnits
        subscription.currencyCode = values.money.currency.rawValue
        subscription.billingCycleCode = values.billingCycle.rawValue
        subscription.startedAt = values.startedAt
        subscription.nextRenewalAt = values.nextRenewalAt
        subscription.categoryCode = values.category.rawValue
        subscription.isActive = values.isActive
        try saveOrRollback()
    }

    func delete(_ subscriptions: [RecurringSubscription]) throws {
        for subscription in subscriptions {
            context.delete(subscription)
        }
        try saveOrRollback()
    }

    private func saveOrRollback() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
