import Foundation

extension [CategorySummary] {
    func largestFirst() -> [CategorySummary] {
        enumerated()
            .sorted { first, second in
                for currency in Currency.allCases {
                    let left = first.element.amount(in: currency)
                    let right = second.element.amount(in: currency)
                    if left != right { return left > right }
                }
                return first.offset < second.offset
            }
            .map { $0.element }
    }
}

private extension CategorySummary {
    func amount(in currency: Currency) -> Int {
        totals.first { $0.currency == currency }?.minorUnits ?? 0
    }
}
