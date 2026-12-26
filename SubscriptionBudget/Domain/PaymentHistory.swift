import Foundation

struct PaymentHistory: Equatable, Sendable {
    struct Entry: Equatable, Identifiable, Sendable {
        let payment: PlannedPayment
        let change: Money?

        var id: Date { payment.date }
    }

    struct Year: Equatable, Identifiable, Sendable {
        let start: Date
        let entries: [Entry]
        let totals: [Money]

        var id: Date { start }
    }

    let years: [Year]

    init(newestFirst payments: [PlannedPayment], calendar: Calendar) throws {
        let entries = payments.indices.map { index in
            Entry(
                payment: payments[index],
                change: Self.change(
                    from: index + 1 < payments.count ? payments[index + 1].money : nil,
                    to: payments[index].money
                )
            )
        }
        let grouped = Dictionary(grouping: entries) {
            calendar.dateInterval(of: .year, for: $0.payment.date)?.start ?? $0.payment.date
        }
        years = try grouped.keys.sorted(by: >).map { start in
            let entries = grouped[start] ?? []
            return Year(
                start: start,
                entries: entries,
                totals: try SpendingCalculator.totalsByCurrency(of: entries.map(\.payment.money))
            )
        }
    }

    private static func change(from previous: Money?, to current: Money) -> Money? {
        guard let previous, previous.currency == current.currency, previous != current else { return nil }
        let (difference, overflow) = current.minorUnits.subtractingReportingOverflow(previous.minorUnits)
        return overflow ? nil : Money(minorUnits: difference, currency: current.currency)
    }
}
