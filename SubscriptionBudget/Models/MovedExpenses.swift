import Foundation

struct MovedExpenses: Equatable, Identifiable, Sendable {
    let id = UUID()
    let category: SpendingCategory
    let previousCodes: [UUID: String]

    var count: Int { previousCodes.count }
}
