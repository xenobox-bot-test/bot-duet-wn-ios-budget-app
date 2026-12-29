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
    let id: UUID
    let record: SubscriptionRecord
    let nextRenewalAt: Date
}

struct CSVExporter {
    static let expenseColumns = ["date", "title", "category", "amount", "currency", "note"]
    static let subscriptionColumns = [
        "name", "category", "amount", "currency",
        "cycle", "started_at", "next_renewal_at", "active"
    ]
    static let subscriptionDetailColumns = [
        "renewal_anchor_at", "paused_at", "pauses",
        "past_terms", "past_categories", "reminder_days_before", "id", "note"
    ]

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
            header: Self.subscriptionColumns + Self.subscriptionDetailColumns,
            rows: rows
                .sorted {
                    ($0.record.name, $0.record.startedAt, $0.id.uuidString)
                        < ($1.record.name, $1.record.startedAt, $1.id.uuidString)
                }
                .map { fields($0) }
        )
    }

    func year(_ summary: YearSummary, categoryName: (SpendingCategory) -> String) -> CSVDocument {
        func rows(_ name: String, totals: [Money], in monthTotals: [[Money]]) -> [[String]] {
            totals.map { total in
                let amounts = monthTotals.map { money in
                    amount(money.first { $0.currency == total.currency } ?? .zero(total.currency))
                }
                return [name, total.currency.rawValue] + amounts + [amount(total)]
            }
        }
        let categories = summary.categories.flatMap { category in
            rows(
                categoryName(category.category),
                totals: category.totals,
                in: summary.months.map { $0.categoryTotals[category.category] ?? [] }
            )
        }
        return CSVDocument(
            header: ["분류", "통화"] + summary.months.map { String(day($0.start).dropLast(3)) } + ["합계"],
            rows: categories + rows("전체", totals: summary.totals, in: summary.months.map(\.totals))
        )
    }

    func pauses(_ record: SubscriptionRecord) -> String {
        record.pauses
            .map { "\(day($0.pausedAt))~\(day($0.resumedAt))" }
            .joined(separator: "; ")
    }

    func pastTerms(_ record: SubscriptionRecord) -> String {
        record.pastTerms
            .compactMap { terms in
                Currency(rawValue: terms.currencyCode).map { currency in
                    [
                        month(terms.endsBeforeMonth),
                        amount(Money(minorUnits: terms.amountMinorUnits, currency: currency)),
                        currency.rawValue,
                        terms.billingCycleCode,
                        day(terms.nextRenewalAt)
                    ].joined(separator: " ")
                }
            }
            .joined(separator: "; ")
    }

    func pastCategories(_ record: SubscriptionRecord) -> String {
        record.pastCategories
            .map { "\(month($0.endsBeforeMonth)) \($0.categoryCode)" }
            .joined(separator: "; ")
    }

    private func fields(_ row: SubscriptionExportRow) -> [String] {
        let record = row.record
        return [
            record.name,
            record.category.rawValue,
            amount(record.money),
            record.money.currency.rawValue,
            record.cycle.rawValue,
            day(record.startedAt),
            day(row.nextRenewalAt),
            record.isActive ? "true" : "false",
            day(record.renewalAnchor),
            record.pausedAt.map(day) ?? "",
            pauses(record),
            pastTerms(record),
            pastCategories(record),
            record.reminder.map { String($0.rawValue) } ?? "",
            row.id.uuidString,
            record.note
        ]
    }

    private func month(_ index: Int) -> String {
        String(format: "<%04d-%02d", index / 12, index % 12 + 1)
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
