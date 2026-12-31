import Foundation

enum ExpenseDraftError: Error, Equatable {
    case emptyTitle
    case invalidAmount
}

struct ValidExpense: Equatable, Sendable {
    let title: String
    let money: Money
    let spentAt: Date
    let category: SpendingCategory
    let note: String
    var receipt: Data?
}

struct ExpenseDraft: Equatable {
    var title = ""
    var instalments = 1
    var amountText = ""
    var currency = Currency.krw
    var spentAt: Date
    var category = SpendingCategory.other
    var note = ""
    var receipt: Data?
    private var startingNote = ""

    init(today: Date) {
        spentAt = today
    }

    init(category: SpendingCategory, monthOf month: Date, today: Date, calendar: Calendar) {
        self.init(closestTo: today, in: .month, of: month, calendar: calendar)
        self.category = category
    }

    init(closestTo today: Date, in component: Calendar.Component, of date: Date, calendar: Calendar) {
        self.init(today: today)
        guard
            let interval = calendar.dateInterval(of: component, for: date),
            !(interval.start <= today && today < interval.end)
        else { return }
        let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.start
        spentAt = today < interval.start ? interval.start : lastDay
    }

    init(tag: String, today: Date, in period: Range<Date>, lastDay: Date?) {
        self.init(today: period.contains(today) ? today : lastDay ?? period.lowerBound)
        startingNote = "\(tag) "
        note = startingNote
    }

    init(expense: Expense, calendar: Calendar, locale: Locale = .current) throws {
        let money = try expense.money()
        title = expense.title
        amountText = AmountParser.editableText(for: money, locale: locale)
        currency = money.currency
        spentAt = expense.spentDate(in: calendar)
        category = expense.category
        note = expense.note
        receipt = expense.receipt
    }

    var isUntouched: Bool {
        title.isEmpty && amountText.isEmpty && note == startingNote && receipt == nil
    }

    mutating func fill(from frequent: FrequentExpense, locale: Locale = .current) {
        title = frequent.latest.title
        amountText = AmountParser.editableText(for: frequent.latest.money, locale: locale)
        currency = frequent.latest.money.currency
        category = frequent.latest.category
    }

    mutating func fillAmount(from last: ValidExpense, locale: Locale = .current) {
        fillAmount(last.money, locale: locale)
    }

    mutating func fillAmount(_ money: Money, locale: Locale = .current) {
        amountText = AmountParser.editableText(for: money, locale: locale)
        currency = money.currency
    }

    func repeated(on day: Date, named title: String? = nil) -> ExpenseDraft {
        var copy = self
        copy.title = title ?? self.title
        copy.spentAt = day
        copy.receipt = nil
        copy.instalments = 1
        return copy
    }

    func daysAgo(from today: Date, calendar: Calendar) -> Int {
        -DayDistance(from: today, to: spentAt, calendar: calendar).days
    }

    mutating func move(toDaysAgo days: Int, from today: Date, calendar: Calendar) {
        spentAt = calendar.date(byAdding: .day, value: -days, to: today) ?? today
    }

    var next: ExpenseDraft {
        var draft = ExpenseDraft(today: spentAt)
        draft.currency = currency
        draft.startingNote = startingNote
        draft.note = startingNote
        return draft
    }

    func validated(locale: Locale = .current) throws -> ValidExpense {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { throw ExpenseDraftError.emptyTitle }
        guard
            let money = AmountParser.parse(amountText, currency: currency, locale: locale),
            money.minorUnits > 0
        else { throw ExpenseDraftError.invalidAmount }
        return ValidExpense(
            title: trimmedTitle,
            money: money,
            spentAt: spentAt,
            category: category,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            receipt: receipt
        )
    }
}
