import Foundation

struct RecordedEntry<Values: Equatable & Sendable>: Equatable, Sendable {
    let id: UUID
    let values: Values?
}

struct ImportPlan<Values: Equatable & Sendable>: Equatable, Sendable {
    struct Conflict: Equatable, Identifiable, Sendable {
        let row: ImportRow<Values>
        let recorded: Values?

        var id: Int { row.id }
    }

    let newRows: [ImportRow<Values>]
    let conflicts: [Conflict]
    let unchangedCount: Int

    init<Identity: Hashable, Likeness: Hashable>(
        _ rows: [ImportRow<Values>],
        besides recorded: [RecordedEntry<Values>],
        identity: (Values) -> Identity,
        likeness: (Values) -> Likeness
    ) {
        let indexByID = Dictionary(zip(recorded.map(\.id), recorded.indices)) { first, _ in first }
        var unclaimed = Set(recorded.indices)
        var conflicts: [Conflict] = []
        var unchangedCount = 0

        var unmatched = rows.filter { row in
            guard
                let index = row.recordID.flatMap({ indexByID[$0] }),
                unclaimed.remove(index) != nil
            else { return true }
            let values = recorded[index].values
            if values.map(identity) == identity(row.values) {
                unchangedCount += 1
            } else {
                conflicts.append(Conflict(row: row, recorded: values))
            }
            return false
        }

        func claim<Key: Hashable>(by key: (Values) -> Key, _ claimed: (ImportRow<Values>, Values) -> Void) {
            var waiting: [Key: [Int]] = [:]
            for index in unclaimed.sorted(by: >) {
                guard let values = recorded[index].values else { continue }
                waiting[key(values), default: []].append(index)
            }
            unmatched = unmatched.filter { row in
                guard
                    let index = waiting[key(row.values)]?.popLast(),
                    let values = recorded[index].values
                else { return true }
                unclaimed.remove(index)
                claimed(row, values)
                return false
            }
        }

        claim(by: identity) { _, _ in unchangedCount += 1 }
        claim(by: likeness) { conflicts.append(Conflict(row: $0, recorded: $1)) }

        var usedIDs = Set(indexByID.keys)
        newRows = unmatched.map { row in
            var row = row
            if let id = row.recordID, !usedIDs.insert(id).inserted {
                row.recordID = nil
            }
            return row
        }
        self.conflicts = conflicts.sorted { $0.id < $1.id }
        self.unchangedCount = unchangedCount
    }

    init<Identity: Hashable>(
        _ rows: [ImportRow<Values>],
        besides recorded: [RecordedEntry<Values>],
        identity: (Values) -> Identity
    ) {
        self.init(rows, besides: recorded, identity: identity, likeness: identity)
    }
}
