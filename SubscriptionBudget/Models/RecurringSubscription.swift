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

    init(
        id: UUID = UUID(),
        name: String,
        money: Money,
        billingCycle: BillingCycle,
        startedAt: Date,
        nextRenewalAt: Date,
        category: SpendingCategory = .other,
        isActive: Bool = true,
        pausedAt: Date? = nil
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

    func setActive(_ active: Bool, at date: Date) {
        guard active != isActive else { return }
        if active, let pausedAt {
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
            schedule: schedule(cycle: charge.cycle, nextRenewalAt: nextRenewalAt),
            pastTerms: try pastTerms.map { terms in
                let charge = try Self.charge(
                    amountMinorUnits: terms.amountMinorUnits,
                    currencyCode: terms.currencyCode,
                    billingCycleCode: terms.billingCycleCode
                )
                return PlannedTerms(
                    money: charge.money,
                    schedule: schedule(cycle: charge.cycle, nextRenewalAt: terms.nextRenewalAt),
                    endsBeforeMonth: terms.endsBeforeMonth
                )
            },
            pastCategories: pastCategories
        )
    }

    private func schedule(cycle: BillingCycle, nextRenewalAt: Date) -> RenewalSchedule {
        RenewalSchedule(
            cycle: cycle,
            startedAt: startedAt,
            nextRenewalAt: nextRenewalAt,
            pausedAt: pausedAt,
            pauses: pauses
        )
    }

    func upcomingRenewal(onOrAfter date: Date, calendar: Calendar) -> Date {
        guard isActive, let schedule = try? planned(in: calendar).schedule else { return nextRenewalAt }
        return schedule.nextPayment(onOrAfter: date, calendar: calendar)
    }

    func exportRow(today: Date, calendar: Calendar) throws -> SubscriptionExportRow {
        let charge = try self.charge()
        return SubscriptionExportRow(
            name: name,
            category: category,
            money: charge.money,
            cycle: charge.cycle,
            startedAt: startedAt,
            nextRenewalAt: upcomingRenewal(onOrAfter: today, calendar: calendar),
            isActive: isActive
        )
    }
}
