import Foundation
import SwiftData

@MainActor
struct SubscriptionStore {
    let context: ModelContext

    @discardableResult
    func add(
        _ values: ValidSubscription,
        at date: Date = .now,
        calendar: Calendar = .current
    ) throws -> RecurringSubscription {
        let subscription = RecurringSubscription(
            name: values.name,
            money: values.money,
            billingCycle: values.billingCycle,
            startedAt: values.startedAt,
            nextRenewalAt: values.nextRenewalAt,
            category: values.category,
            isActive: values.isActive,
            pausedAt: values.isActive ? nil : date,
            timeZone: calendar.timeZone,
            reminder: values.reminder
        )
        context.insert(subscription)
        try context.saveOrRollback()
        return subscription
    }

    func update(
        _ subscription: RecurringSubscription,
        with values: ValidSubscription,
        rewritingHistory: Bool = false,
        at date: Date = .now,
        calendar: Calendar = .current
    ) throws {
        subscription.moveDates(to: calendar)
        subscription.setActive(values.isActive, at: date)
        subscription.setTerms(
            money: values.money,
            billingCycle: values.billingCycle,
            nextRenewalAt: values.nextRenewalAt,
            at: date,
            calendar: calendar,
            rewritingHistory: rewritingHistory
        )
        subscription.setCategory(
            values.category,
            at: date,
            calendar: calendar,
            rewritingHistory: rewritingHistory
        )
        subscription.name = values.name
        subscription.startedAt = values.startedAt
        subscription.reminderDaysBefore = values.reminder?.rawValue
        try context.saveOrRollback()
    }

    func pause(
        _ subscription: RecurringSubscription,
        at date: Date = .now,
        calendar: Calendar = .current
    ) throws {
        subscription.moveDates(to: calendar)
        subscription.setActive(false, at: date)
        try context.saveOrRollback()
    }

    func delete(_ subscriptions: [RecurringSubscription]) throws {
        for subscription in subscriptions {
            context.delete(subscription)
        }
        try context.saveOrRollback()
    }
}
