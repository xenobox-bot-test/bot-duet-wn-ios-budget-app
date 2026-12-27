import Foundation

enum BillingCycle: String, CaseIterable, Codable, Hashable, Sendable {
    case monthly
    case quarterly
    case halfYearly
    case yearly

    var monthsPerCycle: Int {
        switch self {
        case .monthly: 1
        case .quarterly: 3
        case .halfYearly: 6
        case .yearly: 12
        }
    }
}

struct RecurringCharge: Equatable, Sendable {
    let money: Money
    let cycle: BillingCycle
}
