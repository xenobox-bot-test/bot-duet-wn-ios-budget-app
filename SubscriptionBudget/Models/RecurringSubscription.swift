import Foundation
import SwiftData

@Model
final class RecurringSubscription {
    @Attribute(.unique) var id: UUID = UUID()
    var name: String = ""
    var amountMinorUnits: Int = 0
    var currencyCode: String = "KRW"
    var billingCycleCode: String = "monthly"
    var startedAt: Date = Date.distantPast
    var nextRenewalAt: Date = Date.distantPast
    var categoryCode: String = "other"
    var isActive: Bool = true
    var pausedAt: Date?
    var pauses: [PausePeriod] = []
    var pastTerms: [PastTerms] = []
    var pastCategories: [PastCategory] = []
    var timeZoneIdentifier: String?
    var reminderDaysBefore: Int?
    var note: String = ""

    init(
        id: UUID = UUID(),
        name: String,
        money: Money,
        billingCycle: BillingCycle,
        startedAt: Date,
        nextRenewalAt: Date,
        category: SpendingCategory = .other,
        isActive: Bool = true,
        pausedAt: Date? = nil,
        timeZone: TimeZone = .current,
        reminder: ReminderTiming? = nil,
        note: String = ""
    ) {
        self.id = id
        self.name = name
        self.amountMinorUnits = money.minorUnits
        self.currencyCode = money.currency.rawValue
        self.billingCycleCode = billingCycle.rawValue
        self.startedAt = startedAt
        self.nextRenewalAt = nextRenewalAt
        self.categoryCode = category.rawValue
        self.isActive = isActive
        self.pausedAt = pausedAt
        self.timeZoneIdentifier = timeZone.identifier
        self.reminderDaysBefore = reminder?.rawValue
        self.note = note
    }

    convenience init(id: UUID, record: SubscriptionRecord, timeZone: TimeZone) {
        self.init(
            id: id,
            name: record.name,
            money: record.money,
            billingCycle: record.cycle,
            startedAt: record.startedAt,
            nextRenewalAt: record.renewalAnchor,
            category: record.category,
            isActive: record.isActive,
            pausedAt: record.pausedAt,
            timeZone: timeZone,
            reminder: record.reminder,
            note: record.note
        )
        pauses = record.pauses
        pastTerms = record.pastTerms
        pastCategories = record.pastCategories
    }

    var reminder: ReminderTiming? {
        reminderDaysBefore.flatMap(ReminderTiming.init(rawValue:))
    }

    func reminderSource(in calendar: Calendar) -> ReminderSource? {
        guard isActive, let reminder, let planned = try? planned(in: calendar) else {
            return nil
        }
        return ReminderSource(
            id: id, name: name, money: planned.money, timing: reminder, schedule: planned.schedule
        )
    }

    func startDate(in calendar: Calendar) -> Date {
        local(startedAt, in: calendar)
    }

    func renewalDate(in calendar: Calendar) -> Date {
        local(nextRenewalAt, in: calendar)
    }

    func lastDay(in calendar: Calendar) -> Date? {
        guard !isActive else { return nil }
        return pausedAt.map { local($0, in: calendar) }
    }

    func moveDates(to calendar: Calendar) {
        let movedPauses = localPauses(in: calendar)
        let movedTerms = localTerms(in: calendar)
        startedAt = startDate(in: calendar)
        nextRenewalAt = renewalDate(in: calendar)
        pausedAt = pausedAt.map { local($0, in: calendar) }
        pauses = movedPauses
        pastTerms = movedTerms
        timeZoneIdentifier = calendar.timeZone.identifier
    }

    private func local(_ date: Date, in calendar: Calendar) -> Date {
        WallClock.move(date, fromZoneNamed: timeZoneIdentifier, to: calendar.timeZone)
    }

    private func localTerms(in calendar: Calendar) -> [PastTerms] {
        pastTerms.map { $0.renewing(at: local($0.nextRenewalAt, in: calendar)) }
    }

    private func localPauses(in calendar: Calendar) -> [PausePeriod] {
        pauses.map {
            PausePeriod(
                pausedAt: local($0.pausedAt, in: calendar),
                resumedAt: local($0.resumedAt, in: calendar)
            )
        }
    }

    var category: SpendingCategory {
        SpendingCategory(rawValue: categoryCode) ?? .other
    }

    func charge() throws -> RecurringCharge {
        try Self.charge(
            amountMinorUnits: amountMinorUnits,
            currencyCode: currencyCode,
            billingCycleCode: billingCycleCode
        )
    }

    private static func charge(
        amountMinorUnits: Int,
        currencyCode: String,
        billingCycleCode: String
    ) throws -> RecurringCharge {
        guard let currency = Currency(rawValue: currencyCode) else {
            throw ModelValueError.unsupportedCurrency(currencyCode)
        }
        guard let cycle = BillingCycle(rawValue: billingCycleCode) else {
            throw ModelValueError.unsupportedBillingCycle(billingCycleCode)
        }
        return RecurringCharge(
            money: Money(minorUnits: amountMinorUnits, currency: currency),
            cycle: cycle
        )
    }

    var hasPayments: Bool {
        isActive || pausedAt != nil
    }

    func savedByPausing(until today: Date, calendar: Calendar) -> Money? {
        guard !isActive, let planned = try? planned(in: calendar) else { return nil }
        let count = planned.schedule.skippedPaymentCount(until: today, calendar: calendar)
        return try? SpendingCalculator
            .totalsByCurrency(of: Array(repeating: planned.money, count: count))
            .first { $0.minorUnits > 0 }
    }

    func setActive(_ active: Bool, at date: Date) {
        guard active != isActive else { return }
        if active, let pausedAt, pausedAt < date {
            pauses.append(PausePeriod(pausedAt: pausedAt, resumedAt: date))
        }
        pausedAt = active ? nil : date
        isActive = active
    }

    func setTerms(
        money: Money,
        billingCycle: BillingCycle,
        nextRenewalAt renewal: Date,
        at date: Date,
        calendar: Calendar,
        rewritingHistory: Bool
    ) {
        if rewritingHistory {
            pastTerms = []
        } else if money.minorUnits != amountMinorUnits
            || money.currency.rawValue != currencyCode
            || billingCycle.rawValue != billingCycleCode
            || !calendar.isDate(renewal, inSameDayAs: nextRenewalAt) {
            keepCurrentTerms(beforeMonthOf: date, calendar: calendar)
        }
        amountMinorUnits = money.minorUnits
        currencyCode = money.currency.rawValue
        billingCycleCode = billingCycle.rawValue
        nextRenewalAt = renewal
    }

    private func keepCurrentTerms(beforeMonthOf date: Date, calendar: Calendar) {
        guard let month = historyMonth(
            for: date,
            after: pastTerms.last?.endsBeforeMonth,
            calendar: calendar
        ) else { return }
        pastTerms.append(
            PastTerms(
                amountMinorUnits: amountMinorUnits,
                currencyCode: currencyCode,
                billingCycleCode: billingCycleCode,
                nextRenewalAt: nextRenewalAt,
                endsBeforeMonth: month
            )
        )
    }

    func setCategory(
        _ category: SpendingCategory,
        at date: Date,
        calendar: Calendar,
        rewritingHistory: Bool
    ) {
        if rewritingHistory {
            pastCategories = []
        } else if category.rawValue != categoryCode,
            let month = historyMonth(
                for: date,
                after: pastCategories.last?.endsBeforeMonth,
                calendar: calendar
            ) {
            pastCategories.append(PastCategory(categoryCode: categoryCode, endsBeforeMonth: month))
        }
        categoryCode = category.rawValue
    }

    private func historyMonth(for date: Date, after lastMonth: Int?, calendar: Calendar) -> Int? {
        let month = MonthIndex.of(date, calendar: calendar)
        let firstMonth = lastMonth ?? MonthIndex.of(startedAt, calendar: calendar)
        return firstMonth < month ? month : nil
    }

    func planned(in calendar: Calendar) throws -> PlannedSubscription {
        let charge = try self.charge()
        return PlannedSubscription(
            id: id,
            name: name,
            category: category,
            money: charge.money,
            schedule: schedule(cycle: charge.cycle, nextRenewalAt: nextRenewalAt, in: calendar),
            pastTerms: try pastTerms.map { terms in
                let charge = try Self.charge(
                    amountMinorUnits: terms.amountMinorUnits,
                    currencyCode: terms.currencyCode,
                    billingCycleCode: terms.billingCycleCode
                )
                return PlannedTerms(
                    money: charge.money,
                    schedule: schedule(
                        cycle: charge.cycle,
                        nextRenewalAt: terms.nextRenewalAt,
                        in: calendar
                    ),
                    endsBeforeMonth: terms.endsBeforeMonth
                )
            },
            pastCategories: pastCategories
        )
    }

    private func schedule(
        cycle: BillingCycle,
        nextRenewalAt: Date,
        in calendar: Calendar
    ) -> RenewalSchedule {
        RenewalSchedule(
            cycle: cycle,
            startedAt: startDate(in: calendar),
            nextRenewalAt: local(nextRenewalAt, in: calendar),
            pausedAt: pausedAt.map { local($0, in: calendar) },
            pauses: localPauses(in: calendar)
        )
    }

    func upcomingRenewal(onOrAfter date: Date, calendar: Calendar) -> Date {
        guard isActive, let schedule = try? planned(in: calendar).schedule else {
            return renewalDate(in: calendar)
        }
        return schedule.nextPayment(onOrAfter: date, calendar: calendar)
    }

    func record(in calendar: Calendar) throws -> SubscriptionRecord {
        let planned = try self.planned(in: calendar)
        return SubscriptionRecord(
            name: name,
            category: category,
            money: planned.money,
            cycle: planned.schedule.cycle,
            startedAt: planned.schedule.startedAt,
            renewalAnchor: planned.schedule.nextRenewalAt,
            isActive: isActive,
            pausedAt: planned.schedule.pausedAt,
            pauses: planned.schedule.pauses,
            pastTerms: localTerms(in: calendar),
            pastCategories: pastCategories,
            reminder: reminder,
            note: note
        )
    }

    func exportRow(today: Date, calendar: Calendar) throws -> SubscriptionExportRow {
        SubscriptionExportRow(
            id: id,
            record: try record(in: calendar),
            nextRenewalAt: upcomingRenewal(onOrAfter: today, calendar: calendar)
        )
    }
}
