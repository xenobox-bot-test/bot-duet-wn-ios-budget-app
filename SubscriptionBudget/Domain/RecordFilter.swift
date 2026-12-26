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

    var isNarrowing: Bool {
        !terms.isEmpty || category != nil || activity != .all
    }

    func matches(expense: Expense) -> Bool {
        !expenses(in: [expense]).isEmpty
    }

    func matches(subscription: RecurringSubscription) -> Bool {
        !subscriptions(in: [subscription]).isEmpty
    }

    func expenses(in expenses: [Expense]) -> [Expense] {
        let terms = terms
        return expenses.filter {
            includes($0.category) && Self.contains(terms, in: [$0.title, $0.note])
        }
    }

    func subscriptions(in subscriptions: [RecurringSubscription]) -> [RecurringSubscription] {
        let terms = terms
        return subscriptions.filter {
            activity.includes(isActive: $0.isActive)
                && includes($0.category)
                && Self.contains(terms, in: [$0.name])
        }
    }

    private var terms: [String] {
        query.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    private func includes(_ candidate: SpendingCategory) -> Bool {
        category == nil || category == candidate
    }

    private static func contains(_ terms: [String], in texts: [String]) -> Bool {
        guard !terms.isEmpty else { return true }
        let options: String.CompareOptions = [
            .caseInsensitive, .diacriticInsensitive, .widthInsensitive
        ]
        return terms.allSatisfy { term in
            texts.contains { $0.range(of: term, options: options, locale: .current) != nil }
        }
    }
}
