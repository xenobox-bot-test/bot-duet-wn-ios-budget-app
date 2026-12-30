import Foundation

struct TitleSpending: Equatable, Identifiable, Sendable {
    struct Key: Hashable, Sendable {
        let title: String
        let currency: Currency

        init(_ values: ValidExpense) {
            title = FrequentExpense.Key.comparable(InstalmentTitle(values.title).name)
            currency = values.money.currency
        }

        func matches(_ values: ValidExpense) -> Bool {
            self == Key(values)
        }
    }

    static let smallestCount = 2

    let id: Key
    let title: String
    let count: Int
    let money: Money

    static func period(yearOf date: Date, today: Date, calendar: Calendar) -> Range<Date>? {
        guard
            let year = calendar.dateInterval(of: .year, for: date),
            let endOfToday = calendar.dateInterval(of: .day, for: today)?.end,
            year.start < endOfToday
        else { return nil }
        return year.start..<min(year.end, endOfToday)
    }

    static func most(in expenses: [ValidExpense], limit: Int = 5) throws -> [TitleSpending] {
        try Dictionary(grouping: expenses, by: Key.init)
            .compactMap { key, group in
                guard
                    group.count >= smallestCount,
                    let latest = group.max(by: { $0.spentAt < $1.spentAt }),
                    let total = try SpendingCalculator.totalsByCurrency(of: group.map(\.money)).first
                else { return nil }
                return TitleSpending(id: key, title: InstalmentTitle(latest.title).name, count: group.count, money: total)
            }
            .sorted {
                let first = (Currency.allCases.firstIndex(of: $0.id.currency) ?? 0, -$0.money.minorUnits)
                let second = (Currency.allCases.firstIndex(of: $1.id.currency) ?? 0, -$1.money.minorUnits)
                return first == second ? $0.id.title < $1.id.title : first < second
            }
            .prefix(limit)
            .map { $0 }
    }
}
