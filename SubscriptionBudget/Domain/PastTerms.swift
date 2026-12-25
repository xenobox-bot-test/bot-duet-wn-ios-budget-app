import Foundation

struct PastTerms: Codable, Equatable, Hashable, Sendable {
    let amountMinorUnits: Int
    let currencyCode: String
    let billingCycleCode: String
    let nextRenewalAt: Date
    let endsBeforeMonth: Int
}

enum MonthIndex {
    static func of(_ date: Date, calendar: Calendar) -> Int {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month], from: date)
        return (parts.year ?? 0) * 12 + (parts.month ?? 1) - 1
    }
}
