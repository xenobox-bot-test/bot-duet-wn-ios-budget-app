import Foundation

enum SummaryRow: String, CaseIterable, Identifiable, Sendable {
    case upcomingPayments
    case monthComparison
    case spentToday
    case spentThisWeek
    case noSpendDays
    case forecast
    case largestExpenses

    var id: Self { self }
}

struct HiddenSummaryRows: RawRepresentable, Equatable, Sendable {
    static let key = "hiddenSummaryRows"

    private var hidden: Set<SummaryRow> = []

    init() {}

    init?(rawValue: String) {
        hidden = Set(rawValue.split(separator: ",").compactMap { SummaryRow(rawValue: String($0)) })
    }

    var rawValue: String {
        SummaryRow.allCases.filter(hidden.contains).map(\.rawValue).joined(separator: ",")
    }

    func shows(_ row: SummaryRow) -> Bool {
        !hidden.contains(row)
    }

    mutating func set(_ row: SummaryRow, isShown: Bool) {
        if isShown {
            hidden.remove(row)
        } else {
            hidden.insert(row)
        }
    }
}
