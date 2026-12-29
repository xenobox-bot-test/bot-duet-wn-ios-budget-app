import Foundation

extension Array {
    func largestFirst(by totals: (Element) -> [Money]) -> [Element] {
        let amounts = map { element in
            let money = totals(element)
            return Currency.allCases.map { currency in
                money.first { $0.currency == currency }?.minorUnits ?? 0
            }
        }
        return indices
            .sorted { first, second in
                amounts[first] == amounts[second]
                    ? first < second
                    : amounts[second].lexicographicallyPrecedes(amounts[first])
            }
            .map { self[$0] }
    }
}

extension [CategorySummary] {
    func largestFirst() -> [CategorySummary] {
        largestFirst { $0.totals }
    }
}
