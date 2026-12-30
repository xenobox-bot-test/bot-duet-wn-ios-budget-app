import Foundation
import SwiftData

@MainActor
struct RecentTags {
    private static let readNotes = 500

    let context: ModelContext

    func fromExpenses() throws -> [String] {
        try NoteTags.recent(in: expenseNotes() + subscriptionNotes())
    }

    func fromSubscriptions() throws -> [String] {
        try NoteTags.recent(in: subscriptionNotes() + expenseNotes())
    }

    private func expenseNotes() throws -> [String] {
        var noted = FetchDescriptor<Expense>(
            predicate: #Predicate { $0.note != "" },
            sortBy: [SortDescriptor(\.spentAt, order: .reverse)]
        )
        noted.fetchLimit = Self.readNotes
        return try context.fetch(noted).map(\.note)
    }

    private func subscriptionNotes() throws -> [String] {
        try context.fetch(
            FetchDescriptor<RecurringSubscription>(sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
        ).map(\.note)
    }
}
