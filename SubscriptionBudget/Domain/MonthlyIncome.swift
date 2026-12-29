import Foundation

struct MonthlyIncome: RawRepresentable, Equatable, Sendable {
    static let key = "monthlyIncome"
    static let savingGoalKey = "savingGoal"

    private(set) var amounts: [Int: Int] = [:]

    init() {}

    init?(rawValue: String) {
        for entry in rawValue.split(separator: ";") {
            let parts = entry.split(separator: "=")
            guard
                parts.count == 2,
                let month = Int(parts[0]),
                let amount = Int(parts[1]), amount >= 0
            else { return nil }
            amounts[month] = amount
        }
    }

    var rawValue: String {
        amounts
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: ";")
    }

    func money(inMonthOf date: Date, calendar: Calendar) -> Money? {
        let month = MonthIndex.of(date, calendar: calendar)
        let latest = amounts.keys.filter { $0 <= month }.max() ?? amounts.keys.min()
        guard let latest, let amount = amounts[latest], amount > 0 else { return nil }
        return Money(minorUnits: amount, currency: .krw)
    }

    func savingGoal(inMonthOf date: Date, calendar: Calendar) -> Money? {
        let month = MonthIndex.of(date, calendar: calendar)
        guard amounts.keys.contains(where: { $0 <= month }) else { return nil }
        return money(inMonthOf: date, calendar: calendar)
    }

    mutating func set(
        _ text: String,
        fromMonthOf date: Date,
        calendar: Calendar,
        locale: Locale = .current
    ) {
        let month = MonthIndex.of(date, calendar: calendar)
        let amount = AmountParser.parse(text, currency: .krw, locale: locale)?.minorUnits ?? 0
        let hasEarlier = amounts.keys.contains { $0 < month }
        amounts[month] = amount > 0 || hasEarlier ? amount : nil
    }
}

struct IncomeShare: Equatable, Sendable {
    let fraction: Double

    init?(cost: Money?, income: Money?) {
        guard
            let cost, let income,
            cost.currency == income.currency, cost.minorUnits > 0, income.minorUnits > 0
        else { return nil }
        fraction = Double(cost.minorUnits) / Double(income.minorUnits)
    }

    func formatted(locale: Locale) -> String {
        guard fraction >= 0.001 else { return "0.1%보다 적음" }
        return fraction.formatted(.percent.precision(.fractionLength(0...1)).locale(locale))
    }
}

struct SavingProgress: Equatable, Sendable {
    let difference: Money
    let isReached: Bool

    init?(balance: IncomeBalance, goal: Money?) {
        guard let goal, goal.currency == balance.difference.currency, goal.minorUnits > 0 else { return nil }
        let left = balance.isOverspent ? -balance.difference.minorUnits : balance.difference.minorUnits
        difference = Money(minorUnits: abs(left - goal.minorUnits), currency: goal.currency)
        isReached = left >= goal.minorUnits
    }
}

struct IncomeBalance: Equatable, Sendable {
    let difference: Money
    let isOverspent: Bool
    let savedPercent: Int

    init?(income: Money?, spent: Money?) {
        guard
            let income, let spent,
            income.currency == spent.currency, income.minorUnits > 0, spent.minorUnits >= 0
        else { return nil }
        let left = income.minorUnits - spent.minorUnits
        difference = Money(minorUnits: abs(left), currency: income.currency)
        isOverspent = left < 0
        savedPercent = Int(Double(max(left, 0)) / Double(income.minorUnits) * 100)
    }
}
