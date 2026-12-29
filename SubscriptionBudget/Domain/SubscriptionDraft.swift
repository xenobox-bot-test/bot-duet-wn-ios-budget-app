import Foundation

enum SubscriptionDraftError: Error, Equatable {
    case emptyName
    case invalidAmount
    case renewalBeforeStart
}

struct SubscriptionDraft: Equatable {
    var name = ""
    var amountText = ""
    var currency = Currency.krw
    var billingCycle = BillingCycle.monthly
    var startedAt: Date
    var nextRenewalAt: Date
    var category = SpendingCategory.other
    var isActive = true
    var lastDay: Date?
    var reminder: ReminderTiming?
    var note = ""

    init(today: Date, calendar: Calendar) {
        startedAt = today
        nextRenewalAt = today
        suggestRenewal(today: today, calendar: calendar)
    }

    init(
        subscription: RecurringSubscription,
        calendar: Calendar,
        locale: Locale = .current
    ) throws {
        let charge = try subscription.charge()
        name = subscription.name
        amountText = AmountParser.editableText(for: charge.money, locale: locale)
        currency = charge.money.currency
        billingCycle = charge.cycle
        startedAt = subscription.startDate(in: calendar)
        nextRenewalAt = subscription.renewalDate(in: calendar)
        category = subscription.category
        isActive = subscription.isActive
        lastDay = subscription.lastDay(in: calendar)
        reminder = subscription.reminder
        note = subscription.note
    }

    mutating func suggestLastDay(today: Date) {
        lastDay = isActive ? nil : lastDay ?? today
    }

    mutating func startTrial(today: Date, calendar: Calendar) {
        startedAt = calendar.date(byAdding: .month, value: 1, to: today) ?? today
        nextRenewalAt = startedAt
    }

    mutating func endTrial(today: Date, calendar: Calendar) {
        startedAt = today
        suggestRenewal(today: today, calendar: calendar)
    }

    func reminderBeforeFirstPayment(today: Date, calendar: Calendar) -> ReminderTiming? {
        guard isActive, reminder == nil else { return nil }
        let days = DayDistance(from: today, to: startedAt, calendar: calendar).days
        guard days > 0 else { return nil }
        return [.threeDaysBefore, .oneDayBefore].first { days > $0.rawValue } ?? .sameDay
    }

    mutating func suggestRenewal(today: Date, calendar: Calendar) {
        guard DayDistance(from: today, to: startedAt, calendar: calendar).days <= 0 else {
            nextRenewalAt = startedAt
            return
        }
        nextRenewalAt = RenewalSchedule.suggestedRenewal(
            startedAt: startedAt,
            cycle: billingCycle,
            today: today,
            calendar: calendar
        )
    }

    func validated(calendar: Calendar, locale: Locale = .current) throws -> ValidSubscription {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { throw SubscriptionDraftError.emptyName }
        guard
            let money = AmountParser.parse(amountText, currency: currency, locale: locale),
            money.minorUnits > 0
        else { throw SubscriptionDraftError.invalidAmount }
        guard calendar.startOfDay(for: nextRenewalAt) >= calendar.startOfDay(for: startedAt) else {
            throw SubscriptionDraftError.renewalBeforeStart
        }
        return ValidSubscription(
            name: trimmedName,
            money: money,
            billingCycle: billingCycle,
            startedAt: startedAt,
            nextRenewalAt: nextRenewalAt,
            category: category,
            isActive: isActive,
            lastDay: isActive ? nil : lastDay,
            reminder: reminder,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}

struct ValidSubscription: Equatable {
    let name: String
    let money: Money
    let billingCycle: BillingCycle
    let startedAt: Date
    let nextRenewalAt: Date
    let category: SpendingCategory
    let isActive: Bool
    var lastDay: Date?
    var reminder: ReminderTiming?
    var note = ""
}
