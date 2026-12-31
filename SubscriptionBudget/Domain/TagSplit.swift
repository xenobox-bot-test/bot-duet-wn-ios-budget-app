import Foundation

struct TagSplit: Equatable, Sendable {
    let tag: String
    let days: String
    let totals: [Money]
    let categories: [TagSummary.CategoryTotal]
    let people: Int

    var shares: [Money] {
        totals.filter { $0.minorUnits > 0 }.map { $0.share(among: people) }
    }

    func text(categoryName: (SpendingCategory) -> String, locale: Locale) -> String {
        var lines = ["\(tag) (\(days))", "합계: \(totals.formattedList(locale: locale))"]
        if categories.count > 1 {
            lines += categories.map { "\(categoryName($0.category)): \($0.totals.formattedList(locale: locale))" }
        }
        lines += ["", "\(people)명이 \(shares.formattedList(locale: locale))씩 내면 돼요."]
        return lines.joined(separator: "\n")
    }
}
