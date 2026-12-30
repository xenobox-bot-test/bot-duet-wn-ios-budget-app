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
            pausedAt: values.isActive ? nil : values.lastDay ?? date,
            timeZone: calendar.timeZone,
            reminder: values.reminder,
            note: values.note
        )
        context.insert(subscription)
        try context.saveOrRollback()
        return subscription
    }

    func subscriptions(named name: String) throws -> [RecurringSubscription] {
        let name = FrequentExpense.Key.comparable(name)
        guard !name.isEmpty else { return [] }
        return try context.fetch(FetchDescriptor<RecurringSubscription>()).filter {
            FrequentExpense.Key.comparable($0.name) == name
        }
    }

    func plan(
        for file: SubscriptionImport,
        calendar: Calendar = .current
    ) throws -> SubscriptionImportPlan {
        let recorded = try context.fetch(FetchDescriptor<RecurringSubscription>()).map {
            RecordedEntry(id: $0.id, values: try? $0.record(in: calendar))
        }
        return file.plan(besides: recorded, calendar: calendar)
    }

    @discardableResult
    func addNewRows(
        in file: SubscriptionImport,
        keepingReminders: Bool = true,
        calendar: Calendar = .current
    ) throws -> Int {
        let rows = try plan(for: file, calendar: calendar).newRows
        for row in rows {
            var record = row.values
            if !keepingReminders { record.reminder = nil }
            context.insert(
                RecurringSubscription(
                    id: row.recordID ?? UUID(),
                    record: record,
                    timeZone: calendar.timeZone
                )
            )
        }
        try context.saveOrRollback()
        return rows.count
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
        if !values.isActive, let lastDay = values.lastDay {
            subscription.pausedAt = lastDay
        }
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
        subscription.note = values.note
        try context.saveOrRollback()
    }

    func pause(
        _ subscription: RecurringSubscription,
        at date: Date = .now,
        calendar: Calendar = .current
    ) throws {
        try pause([subscription], at: date, calendar: calendar)
    }

    func pause(
        _ subscriptions: [RecurringSubscription],
        at date: Date = .now,
        calendar: Calendar = .current
    ) throws {
        try setActive(false, for: subscriptions, at: date, calendar: calendar)
    }

    func resume(
        _ subscription: RecurringSubscription,
        at date: Date = .now,
        calendar: Calendar = .current
    ) throws {
        try setActive(true, for: [subscription], at: date, calendar: calendar)
    }

    private func setActive(
        _ active: Bool,
        for subscriptions: [RecurringSubscription],
        at date: Date,
        calendar: Calendar
    ) throws {
        for subscription in subscriptions {
            subscription.moveDates(to: calendar)
            subscription.setActive(active, at: date)
        }
        try context.saveOrRollback()
    }

    @discardableResult
    func delete(_ subscription: RecurringSubscription) throws -> DeletedSubscription {
        let deleted = DeletedSubscription(subscription)
        context.delete(subscription)
        try context.saveOrRollback()
        return deleted
    }

    func restore(_ deleted: DeletedSubscription) throws {
        let id = deleted.id
        let recorded = try context.fetchCount(
            FetchDescriptor<RecurringSubscription>(predicate: #Predicate { $0.id == id })
        )
        guard recorded == 0 else { return }
        context.insert(deleted.subscription())
        try context.saveOrRollback()
    }
}
