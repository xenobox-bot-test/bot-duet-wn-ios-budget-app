import Foundation

struct SubscriptionRecord: Hashable, Sendable {
    var name: String
    var category: SpendingCategory
    var money: Money
    var cycle: BillingCycle
    var startedAt: Date
    var renewalAnchor: Date
    var isActive: Bool
    var pausedAt: Date?
    var pauses: [PausePeriod] = []
    var pastTerms: [PastTerms] = []
    var pastCategories: [PastCategory] = []
    var reminder: ReminderTiming?
    var note = ""

    func upcomingRenewal(onOrAfter date: Date, calendar: Calendar) -> Date {
        guard isActive else { return renewalAnchor }
        return RenewalSchedule(cycle: cycle, startedAt: startedAt, nextRenewalAt: renewalAnchor)
            .nextPayment(onOrAfter: date, calendar: calendar)
    }

    func atStartOfDays(in calendar: Calendar) -> SubscriptionRecord {
        var record = self
        record.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        record.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        record.startedAt = calendar.startOfDay(for: startedAt)
        record.renewalAnchor = calendar.startOfDay(for: renewalAnchor)
        record.pausedAt = pausedAt.map(calendar.startOfDay)
        record.pauses = pauses.map {
            PausePeriod(
                pausedAt: calendar.startOfDay(for: $0.pausedAt),
                resumedAt: calendar.startOfDay(for: $0.resumedAt)
            )
        }
        record.pastTerms = pastTerms.map {
            $0.renewing(at: calendar.startOfDay(for: $0.nextRenewalAt))
        }
        return record
    }

    func withoutDetails() -> SubscriptionRecord {
        SubscriptionRecord(
            name: name,
            category: category,
            money: money,
            cycle: cycle,
            startedAt: startedAt,
            renewalAnchor: startedAt,
            isActive: isActive,
            note: note
        )
    }
}

extension PastTerms {
    func renewing(at date: Date) -> PastTerms {
        PastTerms(
            amountMinorUnits: amountMinorUnits,
            currencyCode: currencyCode,
            billingCycleCode: billingCycleCode,
            nextRenewalAt: date,
            endsBeforeMonth: endsBeforeMonth
        )
    }
}
