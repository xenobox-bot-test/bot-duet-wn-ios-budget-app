import Foundation

enum DayShades {
    static let darkest = 3

    static func shades(of totals: [Int: [Money]]) -> [Int: Int] {
        let spent = totals.filter { $0.value.contains { $0.minorUnits > 0 } }
        guard spent.count > 1 else { return [:] }
        let largest = Dictionary(
            spent.values.joined().map { ($0.currency, $0.minorUnits) },
            uniquingKeysWith: max
        )
        return spent.mapValues { day in
            day.map { shade(of: $0.minorUnits, outOf: largest[$0.currency] ?? 0) }.max() ?? 0
        }
    }

    private static func shade(of amount: Int, outOf largest: Int) -> Int {
        guard amount > 0, largest > 0 else { return 0 }
        return max(1, Int((Double(amount) * Double(darkest) / Double(largest)).rounded(.up)))
    }
}
