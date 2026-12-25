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

    func planned() throws -> PlannedSubscription {
        let charge = try self.charge()
        return PlannedSubscription(
            id: id,
            name: name,
            category: category,
            money: charge.money,
            schedule: RenewalSchedule(
                cycle: charge.cycle,
                startedAt: startedAt,
                nextRenewalAt: nextRenewalAt,
                pausedAt: pausedAt,
                pauses: pauses
            )
        )
    }

    func upcomingRenewal(onOrAfter date: Date, calendar: Calendar) -> Date {
        guard isActive, let schedule = try? planned().schedule else { return nextRenewalAt }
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
