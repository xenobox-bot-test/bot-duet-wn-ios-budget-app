import Foundation

struct TaggedExpenses: Equatable, Identifiable, Sendable {
    let id = UUID()
    let tag: String
    let previousNotes: [UUID: String]

    var count: Int { previousNotes.count }
}
