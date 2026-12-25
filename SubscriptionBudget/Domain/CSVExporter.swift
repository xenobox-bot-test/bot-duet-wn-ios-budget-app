import Foundation

struct ExpenseExportRow: Equatable, Sendable {
    let id: UUID
    let date: Date
    let title: String
    let category: SpendingCategory
    let money: Money
    let note: String
}

struct SubscriptionExportRow: Equatable, Sendable {
    let name: String
    let category: SpendingCategory
    let money: Money
    let cycle: BillingCycle
    let startedAt: Date
    let nextRenewalAt: Date
    let isActive: Bool
}

struct CSVExporter {
    static let expenseColumns = ["date", "title", "category", "amount", "currency", "note"]

    let calendar: Calendar

    func expenses(_ rows: [ExpenseExportRow]) -> CSVDocument {
        CSVDocument(
            header: Self.expenseColumns + ["id"],
            rows: rows
                .sorted {
                    ($0.date, $0.title, $0.id.uuidString) < ($1.date, $1.title, $1.id.uuidString)
                }
                .map {
                    [
                        day($0.date),
                        $0.title,
                        $0.category.rawValue,
                        amount($0.money),
                        $0.money.currency.rawValue,
                        $0.note,
                        $0.id.uuidString
                    ]
                }
        )
    }

    func subscriptions(_ rows: [SubscriptionExportRow]) -> CSVDocument {
        CSVDocument(
            header: [
                "name", "category", "amount", "currency",
                "cycle", "started_at", "next_renewal_at", "active"
            ],
            rows: rows
                .sorted { ($0.name, $0.startedAt) < ($1.name, $1.startedAt) }
                .map {
                    [
                        $0.name,
                        $0.category.rawValue,
                        amount($0.money),
                        $0.money.currency.rawValue,
                        $0.cycle.rawValue,
                        day($0.startedAt),
                        day($0.nextRenewalAt),
                        $0.isActive ? "true" : "false"
                    ]
                }
        )
    }

    private func amount(_ money: Money) -> String {
        AmountParser.editableText(for: money, locale: Locale(identifier: "en_US_POSIX"))
    }

    private func day(_ date: Date) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
