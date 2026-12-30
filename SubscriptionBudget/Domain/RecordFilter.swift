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
    var period = RecordPeriod.all
    var tag: String?
    var days: DayRange?
    var hasReceipt = false

    var isNarrowing: Bool {
        !terms.isEmpty || category != nil || activity != .all || period != .all || tag != nil
            || days != nil || hasReceipt
    }

    func matches(expense: Expense, today: Date = .now, calendar: Calendar = .current) -> Bool {
        !expenses(in: [expense], today: today, calendar: calendar).isEmpty
    }

    func matches(subscription: RecurringSubscription) -> Bool {
        !subscriptions(in: [subscription]).isEmpty
    }

    func expenses(
        in expenses: [Expense],
        today: Date = .now,
        calendar: Calendar = .current
    ) -> [Expense] {
        let terms = terms
        let range = days.map { $0.dates(calendar: calendar) }
            ?? period.range(today: today, calendar: calendar)
        return expenses.filter { expense in
            (range.map { $0.contains(expense.spentDate(in: calendar)) } ?? true)
                && includes(expense.category)
                && includes(tagsOf: expense.note)
                && Self.contains(terms, in: [expense.title, expense.note], money: try? expense.money())
                && (!hasReceipt || expense.receipt != nil)
        }
    }

    func subscriptions(in subscriptions: [RecurringSubscription]) -> [RecurringSubscription] {
        let terms = terms
        return subscriptions.filter {
            activity.includes(isActive: $0.isActive)
                && includes($0.category)
                && includes(tagsOf: $0.note)
                && Self.contains(terms, in: [$0.name, $0.note], money: try? $0.charge().money)
        }
    }

    private struct Term {
        let text: String
        let amount: AmountQuery?
    }

    private var terms: [Term] {
        query.split(whereSeparator: \.isWhitespace).map {
            Term(text: String($0), amount: AmountQuery(String($0)))
        }
    }

    private func includes(_ candidate: SpendingCategory) -> Bool {
        category == nil || category == candidate
    }

    private func includes(tagsOf note: String) -> Bool {
        tag.map { NoteTags.contains($0, in: note) } ?? true
    }

    private static func contains(
        _ terms: [Term],
        in texts: [String],
        money: @autoclosure () -> Money?
    ) -> Bool {
        guard !terms.isEmpty else { return true }
        let options: String.CompareOptions = [
            .caseInsensitive, .diacriticInsensitive, .widthInsensitive
        ]
        return terms.allSatisfy { term in
            if texts.contains(where: { $0.range(of: term.text, options: options, locale: .current) != nil }) {
                return true
            }
            guard let amount = term.amount, let recorded = money() else { return false }
            return amount.matches(recorded)
        }
    }
}
