import Foundation

struct TitleSpending: Equatable, Identifiable, Sendable {
    struct Key: Hashable, Sendable {
        let title: String
        let currency: Currency
    }

    static let smallestCount = 2

    let id: Key
    let title: String
    let count: Int
    let money: Money

    static func most(in expenses: [ValidExpense], limit: Int = 5) throws -> [TitleSpending] {
        try Dictionary(grouping: expenses) {
            Key(title: FrequentExpense.Key.comparable($0.title), currency: $0.money.currency)
        }
        .compactMap { key, group in
            guard
                group.count >= smallestCount,
                let latest = group.max(by: { $0.spentAt < $1.spentAt }),
                let total = try SpendingCalculator.totalsByCurrency(of: group.map(\.money)).first
            else { return nil }
            return TitleSpending(id: key, title: latest.title, count: group.count, money: total)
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
