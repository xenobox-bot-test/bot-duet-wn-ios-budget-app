import Foundation

struct CategoryChange: Equatable, Identifiable, Sendable {
    let category: SpendingCategory
    let difference: Money

    var id: SpendingCategory { category }

    static func all(
        in paces: [SpendingCategory: MonthPace], currency: Currency, through day: Int
    ) -> [CategoryChange] {
        SpendingCategory.allCases
            .compactMap { category -> CategoryChange? in
                guard let series = paces[category]?.series.first(where: { $0.currency == currency }) else {
                    return nil
                }
                let units = series.current(through: day).minorUnits - series.previous(through: day).minorUnits
                guard units != 0 else { return nil }
                return CategoryChange(
                    category: category, difference: Money(minorUnits: units, currency: currency)
                )
            }
            .largestFirst { [$0.difference] }
    }

    func sentence(locale: Locale) -> String {
        let amount = Money(minorUnits: abs(difference.minorUnits), currency: difference.currency)
            .formatted(locale: locale)
        return difference.minorUnits > 0 ? "\(amount) 더 썼어요" : "\(amount) 덜 썼어요"
    }
}
