import Foundation

enum ActivityFilter: CaseIterable, Hashable, Sendable {
    case all
    case active
    case paused

    func includes(isActive: Bool) -> Bool {
        switch self {
        case .all: true
        case .active: isActive
        case .paused: !isActive
        }
    }
}

struct RecordFilter: Equatable, Sendable {
    var query = ""
    var category: SpendingCategory?
    var activity = ActivityFilter.all

    func matches(expense: Expense) -> Bool {
        matches(category: expense.category, texts: [expense.title, expense.note])
    }

    func matches(subscription: RecurringSubscription) -> Bool {
        activity.includes(isActive: subscription.isActive)
            && matches(category: subscription.category, texts: [subscription.name])
    }

    private var terms: [String] {
        query.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    private func matches(category candidate: SpendingCategory, texts: [String]) -> Bool {
        guard category == nil || category == candidate else { return false }
        return terms.allSatisfy { term in
            texts.contains {
                Self.normalized($0).localizedStandardContains(Self.normalized(term))
            }
        }
    }

    private static func normalized(_ text: String) -> String {
        text.folding(options: .widthInsensitive, locale: nil)
    }
}
