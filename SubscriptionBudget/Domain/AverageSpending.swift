import Foundation

struct AverageSpending: Equatable, Sendable {
    static let longestSpan = 3

    let money: Money
    let monthCount: Int

    init?(newestMonthFirst months: [Money], currency: Currency) throws {
        let recent = months.prefix(Self.longestSpan)
        guard let oldest = recent.lastIndex(where: { $0.minorUnits > 0 }) else { return nil }
        monthCount = oldest + 1
        let total = try recent.prefix(monthCount).reduce(Money.zero(currency)) { try $0.adding($1) }
        money = Money(minorUnits: total.minorUnits / monthCount, currency: currency)
    }
}
