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
        let offset = monthOffset(to: date, calendar: calendar)
        guard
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
        guard stored < day else { return stored }
        let months = monthOffset(to: day, calendar: calendar)
        let elapsed = months - months % cycle.monthsPerCycle
        for offset in [elapsed, elapsed + cycle.monthsPerCycle] {
            if let payment = self.payment(atMonthOffset: offset, calendar: calendar), payment >= day {
                return payment
            }
        }
        return stored
    }

    func skippedPaymentCount(until today: Date, calendar: Calendar) -> Int {
        guard
            let pausedAt, pausedAt < today,
            let month = calendar.dateInterval(of: .month, for: pausedAt)?.start
        else { return 0 }
        var running = self
        running.pausedAt = nil
        let pause = calendar.startOfDay(for: pausedAt)
        let months = MonthIndex.of(today, calendar: calendar) - MonthIndex.of(pausedAt, calendar: calendar)
        return (0...months)
            .compactMap { calendar.date(byAdding: .month, value: $0, to: month) }
            .compactMap { running.paymentDate(inMonthOf: $0, calendar: calendar) }
            .filter { $0 > pause && $0 <= today }
            .count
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

    private func monthOffset(to date: Date, calendar: Calendar) -> Int {
        MonthIndex.of(date, calendar: calendar) - MonthIndex.of(nextRenewalAt, calendar: calendar)
    }

    private func payment(atMonthOffset offset: Int, calendar: Calendar) -> Date? {
        guard
            let renewalMonth = calendar.dateInterval(of: .month, for: nextRenewalAt)?.start,
            let month = calendar.date(byAdding: .month, value: offset, to: renewalMonth),
            let day = clamped(billingDay(calendar: calendar), toMonthOf: month, calendar: calendar),
            let payment = calendar.date(byAdding: .day, value: day - 1, to: month)
        else { return nil }
        return calendar.startOfDay(for: payment)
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
