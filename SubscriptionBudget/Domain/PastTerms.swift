import Foundation

struct PastTerms: Codable, Equatable, Hashable, Sendable {
    let amountMinorUnits: Int
    let currencyCode: String
    let billingCycleCode: String
    let nextRenewalAt: Date
    let endsBeforeMonth: Int
}

struct PastCategory: Codable, Equatable, Hashable, Sendable {
    let categoryCode: String
    let endsBeforeMonth: Int

    var category: SpendingCategory {
        SpendingCategory(rawValue: categoryCode) ?? .other
    }
}

struct PastLimit: Codable, Equatable, Hashable, Sendable {
    let hasLimit: Bool
    let limitMinorUnits: Int
    let currencyCode: String
    let endsBeforeMonth: Int

    func hasSameLimit(as other: PastLimit) -> Bool {
        guard hasLimit, other.hasLimit else { return hasLimit == other.hasLimit }
        return limitMinorUnits == other.limitMinorUnits && currencyCode == other.currencyCode
    }
}

enum MonthIndex {
    static func of(_ date: Date, calendar: Calendar) -> Int {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month], from: date)
        return (parts.year ?? 0) * 12 + (parts.month ?? 1) - 1
    }
}
