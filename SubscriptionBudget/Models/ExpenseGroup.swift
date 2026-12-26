import Foundation

enum ExpenseOrder: CaseIterable, Hashable, Sendable {
    case newest
    case largest
}

struct ExpenseGroup: Identifiable {
    enum Kind: Hashable {
        case month(Date)
        case currency(String)
    }

    let kind: Kind
    let expenses: [Expense]

    var id: Kind { kind }

    static func groups(of expenses: [Expense], by order: ExpenseOrder, calendar: Calendar) -> [ExpenseGroup] {
        switch order {
        case .newest: months(of: expenses, calendar: calendar)
        case .largest: currencies(of: expenses)
        }
    }

    private static func months(of expenses: [Expense], calendar: Calendar) -> [ExpenseGroup] {
        MonthSection.group(expenses, by: { $0.spentDate(in: calendar) }, calendar: calendar).map {
            ExpenseGroup(kind: .month($0.month), expenses: $0.elements)
        }
    }

    private static func currencies(of expenses: [Expense]) -> [ExpenseGroup] {
        let grouped = Dictionary(grouping: expenses, by: \.currencyCode)
        let known = Currency.allCases.map(\.rawValue).filter { grouped[$0] != nil }
        let unknown = Set(grouped.keys).subtracting(known).sorted()
        return (known + unknown).map { code in
            ExpenseGroup(
                kind: .currency(code),
                expenses: (grouped[code] ?? []).sorted {
                    ($0.amountMinorUnits, $0.spentAt, $1.title) > ($1.amountMinorUnits, $1.spentAt, $0.title)
                }
            )
        }
    }
}
