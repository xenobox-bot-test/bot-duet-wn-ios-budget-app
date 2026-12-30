import SwiftUI

struct WonAmountRow: View {
    @Environment(\.locale) private var locale
    @AppStorage(WonRates.key) private var rates = WonRates()

    let amount: Money?
    let useWon: (Money) -> Void

    var body: some View {
        if let amount, amount.currency != .krw, amount.minorUnits > 0 {
            if let won = rates.won(for: amount) {
                Button("원화 약 \(won.formatted(locale: locale))으로 바꾸기") { useWon(won) }
            } else {
                NavigationLink("환율을 적고 원화로 보기") { WonRatesView() }
            }
        }
    }
}

struct SpendingCurrencyPicker: View {
    static let key = "spendingCurrency"

    @AppStorage(SpendingCurrencyPicker.key) private var currency = Currency.krw

    var body: some View {
        Picker("새 지출의 통화", selection: $currency) {
            ForEach(Currency.allCases, id: \.self) { Text($0.rawValue) }
        }
    }
}
