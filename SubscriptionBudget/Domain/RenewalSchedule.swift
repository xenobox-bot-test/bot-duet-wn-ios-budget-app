import Foundation

struct PausePeriod: Codable, Equatable, Hashable, Sendable {
    let pausedAt: Date
    let resumedAt: Date

    func skips(_ payment: Date, calendar: Calendar) -> Bool {
        payment > calendar.startOfDay(for: pausedAt) && payment < calendar.startOfDay(for: resumedAt)
    }
}

struct RenewalSchedule: Equatable, Sendable {
    let cycle: BillingCycle
    let startedAt: Date
    let nextRenewalAt: Date
    var pausedAt: Date?
    var pauses: [PausePeriod] = []

    func paymentDate(inMonthOf date: Date, calendar: Calendar) -> Date? {
        guard
            let offset = monthOffset(to: date, calendar: calendar),
            offset.isMultiple(of: cycle.monthsPerCycle),
            let payment = self.payment(atMonthOffset: offset, calendar: calendar),
            payment >= calendar.startOfDay(for: startedAt),
            pausedAt.map({ payment <= calendar.startOfDay(for: $0) }) ?? true,
            !pauses.contains(where: { $0.skips(payment, calendar: calendar) })
        else { return nil }
        return payment
    }

    func nextPayment(onOrAfter date: Date, calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: date)
        let stored = calendar.startOfDay(for: nextRenewalAt)
        guard stored < day, let months = monthOffset(to: day, calendar: calendar) else {
            return stored
        }
        let elapsed = months - months % cycle.monthsPerCycle
        for offset in [elapsed, elapsed + cycle.monthsPerCycle] {
            if let payment = self.payment(atMonthOffset: offset, calendar: calendar), payment >= day {
                return payment
            }
        }
        return stored
    }

    static func suggestedRenewal(
        startedAt: Date,
        cycle: BillingCycle,
        today: Date,
        calendar: Calendar
    ) -> Date {
        let schedule = RenewalSchedule(cycle: cycle, startedAt: startedAt, nextRenewalAt: startedAt)
        let first = schedule.payment(atMonthOffset: cycle.monthsPerCycle, calendar: calendar)
            ?? calendar.startOfDay(for: startedAt)
        return max(first, schedule.nextPayment(onOrAfter: today, calendar: calendar))
    }

    private func monthOffset(to date: Date, calendar: Calendar) -> Int? {
        guard
            let targetMonth = calendar.dateInterval(of: .month, for: date)?.start,
            let renewalMonth = calendar.dateInterval(of: .month, for: nextRenewalAt)?.start
        else { return nil }
        return calendar.dateComponents([.month], from: renewalMonth, to: targetMonth).month
    }

    private func payment(atMonthOffset offset: Int, calendar: Calendar) -> Date? {
        guard
            let renewalMonth = calendar.dateInterval(of: .month, for: nextRenewalAt)?.start,
            let month = calendar.date(byAdding: .month, value: offset, to: renewalMonth),
            let day = clamped(billingDay(calendar: calendar), toMonthOf: month, calendar: calendar)
        else { return nil }
        return calendar.date(byAdding: .day, value: day - 1, to: month)
    }

    private func billingDay(calendar: Calendar) -> Int {
        let startDay = calendar.component(.day, from: startedAt)
        let renewalDay = calendar.component(.day, from: nextRenewalAt)
        let clampedStartDay = clamped(startDay, toMonthOf: nextRenewalAt, calendar: calendar)
        return clampedStartDay == renewalDay ? startDay : renewalDay
    }

    private func clamped(_ day: Int, toMonthOf date: Date, calendar: Calendar) -> Int? {
        calendar.range(of: .day, in: .month, for: date).map { min(day, $0.count) }
    }
}
