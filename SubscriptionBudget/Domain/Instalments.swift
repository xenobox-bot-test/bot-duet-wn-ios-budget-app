import Foundation

extension Money {
    func split(into count: Int) -> [Money] {
        guard count > 1 else { return [self] }
        let share = minorUnits / count
        let first = minorUnits - share * (count - 1)
        return (0..<count).map { Money(minorUnits: $0 == 0 ? first : share, currency: currency) }
    }
}

extension ValidExpense {
    func instalments(_ count: Int, calendar: Calendar) -> [ValidExpense] {
        guard count > 1 else { return [self] }
        return money.split(into: count).enumerated().map { index, share in
            ValidExpense(
                title: "\(title) \(index + 1)/\(count)",
                money: share,
                spentAt: calendar.date(byAdding: .month, value: index, to: spentAt) ?? spentAt,
                category: category,
                note: note,
                receipt: index == 0 ? receipt : nil
            )
        }
    }
}

extension ExpenseDraft {
    static let instalmentChoices = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 18, 24, 36]

    func validatedInstalments(calendar: Calendar, locale: Locale = .current) throws -> [ValidExpense] {
        let whole = try validated(locale: locale)
        guard whole.money.minorUnits >= instalments else { throw ExpenseDraftError.invalidAmount }
        return whole.instalments(instalments, calendar: calendar)
    }
}
