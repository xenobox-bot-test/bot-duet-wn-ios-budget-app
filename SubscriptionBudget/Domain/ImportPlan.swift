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

    init<Identity: Hashable>(
        _ rows: [ImportRow<Values>],
        besides recorded: [RecordedEntry<Values>],
        identity: (Values) -> Identity
    ) {
        let indexByID = Dictionary(zip(recorded.map(\.id), recorded.indices)) { first, _ in first }
        var unclaimed = Set(recorded.indices)
        var unmatched: [ImportRow<Values>] = []
        var conflicts: [Conflict] = []
        var unchangedCount = 0

        for row in rows {
            guard
                let index = row.recordID.flatMap({ indexByID[$0] }),
                unclaimed.remove(index) != nil
            else {
                unmatched.append(row)
                continue
            }
            let values = recorded[index].values
            if values.map(identity) == identity(row.values) {
                unchangedCount += 1
            } else {
                conflicts.append(Conflict(row: row, recorded: values))
            }
        }

        var remaining: [Identity: Int] = [:]
        for index in unclaimed {
            guard let values = recorded[index].values else { continue }
            remaining[identity(values), default: 0] += 1
        }
        var usedIDs = Set(indexByID.keys)
        var newRows: [ImportRow<Values>] = []
        for var row in unmatched {
            let key = identity(row.values)
            if let count = remaining[key], count > 0 {
                remaining[key] = count - 1
                unchangedCount += 1
                continue
            }
            if let id = row.recordID, !usedIDs.insert(id).inserted {
                row.recordID = nil
            }
            newRows.append(row)
        }
        self.newRows = newRows
        self.conflicts = conflicts
        self.unchangedCount = unchangedCount
    }
}
