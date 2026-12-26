import Foundation

struct FrequentExpense: Equatable, Identifiable, Sendable {
    struct Key: Hashable, Sendable {
        let title: String
        let category: SpendingCategory

        init(_ values: ValidExpense) {
            title = Self.comparable(values.title)
            category = values.category
        }

        static func comparable(_ title: String) -> String {
            title
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .folding(options: [.caseInsensitive, .widthInsensitive], locale: nil)
        }
    }

    static let dayCount = 90
    static let smallestCount = 2

    let id: Key
    let latest: ValidExpense
    let count: Int

    static func suggestions(
        from expenses: [ValidExpense],
        today: Date,
        calendar: Calendar,
        limit: Int = 3
    ) -> [FrequentExpense] {
        let endOfToday = calendar.dateInterval(of: .day, for: today)?.end ?? today
        guard let start = calendar.date(byAdding: .day, value: -dayCount, to: endOfToday) else { return [] }
        let recent = expenses.filter { $0.spentAt >= start && $0.spentAt < endOfToday }
        return Dictionary(grouping: recent, by: Key.init)
            .compactMap { key, group in
                guard
                    group.count >= smallestCount,
                    let latest = group.max(by: { $0.spentAt < $1.spentAt })
                else { return nil }
                return FrequentExpense(id: key, latest: latest, count: group.count)
            }
            .sorted {
                ($1.count, $1.latest.spentAt, $0.id.title, $0.id.category.rawValue)
                    < ($0.count, $0.latest.spentAt, $1.id.title, $1.id.category.rawValue)
            }
            .prefix(limit)
            .map { $0 }
    }
}
