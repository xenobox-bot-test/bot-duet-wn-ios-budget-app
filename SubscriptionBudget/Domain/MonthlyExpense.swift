import Foundation

struct MonthlyExpense: Equatable, Identifiable, Sendable {
    static let monthCount = 3

    let id: FrequentExpense.Key
    let latest: ValidExpense

    static func suggestions(
        from expenses: [ValidExpense],
        excluding names: [String],
        today: Date,
        calendar: Calendar,
        limit: Int = 2
    ) -> [MonthlyExpense] {
        let known = Set(names.map(FrequentExpense.Key.comparable))
        let endOfToday = calendar.dateInterval(of: .day, for: today)?.end ?? today
        let thisMonth = MonthIndex.of(today, calendar: calendar)
        return Dictionary(grouping: expenses.filter { $0.spentAt < endOfToday }, by: FrequentExpense.Key.init)
            .compactMap { key, group in
                guard !known.contains(key.title), let latest = group.max(by: { $0.spentAt < $1.spentAt }) else {
                    return nil
                }
                let lastMonth = MonthIndex.of(latest.spentAt, calendar: calendar)
                guard thisMonth - lastMonth <= 1 else { return nil }
                let recent = group.filter {
                    lastMonth - MonthIndex.of($0.spentAt, calendar: calendar) < monthCount
                }
                let months = Set(recent.map { MonthIndex.of($0.spentAt, calendar: calendar) })
                guard
                    recent.count == monthCount,
                    months.count == monthCount,
                    recent.allSatisfy({ $0.money == latest.money })
                else { return nil }
                return MonthlyExpense(id: key, latest: latest)
            }
            .sorted {
                ($1.latest.money.minorUnits, $0.id.title, $0.id.category.rawValue)
                    < ($0.latest.money.minorUnits, $1.id.title, $1.id.category.rawValue)
            }
            .prefix(limit)
            .map { $0 }
    }

    func nextDate(after today: Date, calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: latest.spentAt)
        return (1...monthsToSearch(until: today, calendar: calendar))
            .compactMap { calendar.date(byAdding: .month, value: $0, to: day) }
            .first { $0 > today } ?? today
    }

    private func monthsToSearch(until today: Date, calendar: Calendar) -> Int {
        max(1, MonthIndex.of(today, calendar: calendar) - MonthIndex.of(latest.spentAt, calendar: calendar) + 1)
    }
}

extension SubscriptionDraft {
    init(monthly expense: MonthlyExpense, today: Date, calendar: Calendar, locale: Locale = .current) {
        self.init(today: today, calendar: calendar)
        name = expense.latest.title.trimmingCharacters(in: .whitespacesAndNewlines)
        amountText = AmountParser.editableText(for: expense.latest.money, locale: locale)
        currency = expense.latest.money.currency
        category = expense.latest.category
        startedAt = expense.nextDate(after: today, calendar: calendar)
        nextRenewalAt = startedAt
    }
}
