import Foundation

struct TagSpending: Equatable, Identifiable, Sendable {
    let tag: String
    let count: Int
    let totals: [Money]

    var id: String { tag }

    static func all(in expenses: [ValidExpense]) throws -> [TagSpending] {
        let tagged = expenses.filter { !NoteTags.tags(in: $0.note).isEmpty }
        return try NoteTags.distinct(in: tagged.map(\.note))
            .map { tag in
                let group = tagged.filter { NoteTags.contains(tag, in: $0.note) }
                return TagSpending(
                    tag: tag,
                    count: group.count,
                    totals: try SpendingCalculator.totalsByCurrency(of: group.map(\.money))
                )
            }
            .largestFirst { $0.totals }
    }
}
