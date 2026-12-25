import Foundation

enum SpendingCategory: String, CaseIterable, Codable, Hashable, Sendable {
    case food
    case housing
    case transport
    case entertainment
    case productivity
    case health
    case other
}
