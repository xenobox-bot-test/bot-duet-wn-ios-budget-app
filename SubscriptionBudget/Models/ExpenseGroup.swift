import Foundation

enum ExpenseOrder: String, CaseIterable, Hashable, Sendable {
    case newest
    case daily
    case titles
    case largest
}

struct ExpenseGroup: Identifiable {
    enum Kind: Hashable {
        case month(Date)
        case day(Date)
        case title(String)
        case currency(String)
    }

    let kind: Kind
    let expenses: [Expense]

    var id: Kind { kind }

    static func groups(of expenses: [Expense], by order: ExpenseOrder, calendar: Calendar) -> [ExpenseGroup] {
        switch order {
        case .newest: months(of: expenses, calendar: calendar)
        case .daily: days(of: expenses, calendar: calendar)
        case .titles: titles(of: expenses)
        case .largest: currencies(of: expenses)
        }
    }

    static func largest(of expenses: [Expense], calendar: Calendar, count: Int = 3) -> [Expense] {
        groups(of: expenses, by: .largest, calendar: calendar)
            .filter { $0.expenses.count >= count }
            .flatMap { $0.expenses.prefix(count) }
    }

    private static func months(of expenses: [Expense], calendar: Calendar) -> [ExpenseGroup] {
        MonthSection.group(expenses, by: { $0.spentDate(in: calendar) }, calendar: calendar).map {
            ExpenseGroup(kind: .month($0.month), expenses: $0.elements)
        }
    }

    private static func days(of expenses: [Expense], calendar: Calendar) -> [ExpenseGroup] {
        let grouped = Dictionary(grouping: expenses) {
            calendar.startOfDay(for: $0.spentDate(in: calendar))
        }
        return grouped.sorted { $0.key > $1.key }.map { day, expenses in
            ExpenseGroup(
                kind: .day(day),
                expenses: expenses.sorted { ($0.spentAt, $1.title) > ($1.spentAt, $0.title) }
            )
        }
    }

    private static func titles(of expenses: [Expense]) -> [ExpenseGroup] {
        Dictionary(grouping: expenses) {
            FrequentExpense.Key.comparable(InstalmentTitle($0.title).name)
        }
            .sorted { $0.key < $1.key }
            .map { title, expenses in
                ExpenseGroup(kind: .title(title), expenses: expenses.sorted { $0.spentAt > $1.spentAt })
            }
            .largestFirst { group in
                (try? SpendingCalculator.totalsByCurrency(of: group.expenses.map { try $0.money() })) ?? []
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
