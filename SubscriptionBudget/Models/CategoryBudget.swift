import Foundation
import SwiftData

@Model
final class CategoryBudget {
    @Attribute(.unique) var categoryCode: String = "other"
    var limitMinorUnits: Int = 0
    var currencyCode: String = "KRW"
    var hasLimit: Bool = true
    var pastLimits: [PastLimit] = []

    init(scope: BudgetScope, limit: Money? = nil) {
        categoryCode = scope.code
        limitMinorUnits = limit?.minorUnits ?? 0
        currencyCode = (limit?.currency ?? .krw).rawValue
        hasLimit = limit != nil
    }

    convenience init(category: SpendingCategory, limit: Money? = nil) {
        self.init(scope: .category(category), limit: limit)
    }

    func limit() throws -> BudgetLimit? {
        try budgetLimit(
            hasLimit: hasLimit,
            minorUnits: limitMinorUnits,
            currencyCode: currencyCode
        )
    }

    func limit(inMonthOf date: Date, calendar: Calendar) throws -> BudgetLimit? {
        let month = MonthIndex.of(date, calendar: calendar)
        guard let past = pastLimits.first(where: { month < $0.endsBeforeMonth }) else {
            return try limit()
        }
        return try budgetLimit(
            hasLimit: past.hasLimit,
            minorUnits: past.limitMinorUnits,
            currencyCode: past.currencyCode
        )
    }

    func setLimit(_ limit: Money?, at date: Date, calendar: Calendar, rewritingHistory: Bool) {
        let month = MonthIndex.of(date, calendar: calendar)
        let previous = snapshot(endsBeforeMonth: month)
        hasLimit = limit != nil
        if let limit {
            limitMinorUnits = limit.minorUnits
            currencyCode = limit.currency.rawValue
        }
        if rewritingHistory {
            pastLimits = []
            return
        }
        let current = snapshot(endsBeforeMonth: month)
        if !previous.hasSameLimit(as: current),
            pastLimits.last.map({ $0.endsBeforeMonth < month }) ?? true {
            pastLimits.append(previous)
        }
        while let last = pastLimits.last, last.hasSameLimit(as: current) {
            pastLimits.removeLast()
        }
    }

    private func snapshot(endsBeforeMonth month: Int) -> PastLimit {
        PastLimit(
            hasLimit: hasLimit,
            limitMinorUnits: limitMinorUnits,
            currencyCode: currencyCode,
            endsBeforeMonth: month
        )
    }

    private func budgetLimit(
        hasLimit: Bool,
        minorUnits: Int,
        currencyCode: String
    ) throws -> BudgetLimit? {
        guard hasLimit else { return nil }
        guard let currency = Currency(rawValue: currencyCode) else {
            throw ModelValueError.unsupportedCurrency(currencyCode)
        }
        guard let scope = BudgetScope(code: categoryCode) else {
            throw ModelValueError.unsupportedCategory(categoryCode)
        }
        return BudgetLimit(
            scope: scope,
            limit: Money(minorUnits: minorUnits, currency: currency)
        )
    }
}
