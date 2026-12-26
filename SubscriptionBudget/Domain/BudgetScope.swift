import Foundation

enum BudgetScope: Hashable, Sendable {
    case total
    case category(SpendingCategory)

    private static let totalCode = "total"

    init?(code: String) {
        if code == Self.totalCode {
            self = .total
        } else if let category = SpendingCategory(rawValue: code) {
            self = .category(category)
        } else {
            return nil
        }
    }

    func includes(_ category: SpendingCategory) -> Bool {
        self == .total || self == .category(category)
    }

    var code: String {
        switch self {
        case .total: Self.totalCode
        case .category(let category): category.rawValue
        }
    }
}
