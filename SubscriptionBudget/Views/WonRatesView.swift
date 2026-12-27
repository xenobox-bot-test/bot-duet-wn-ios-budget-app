import SwiftUI

struct WonRatesView: View {
    @Environment(\.locale) private var locale
    @AppStorage(WonRates.key) private var rates = WonRates()
    @State private var texts: [Currency: String] = [:]

    var body: some View {
        Form {
            Section {
                ForEach(WonRates.currencies, id: \.self) { currency in
                    let name = "\(WonRates.unit(of: currency)) \(currency.rawValue)"
                    AdaptiveRow {
                        Text(name)
                    } trailing: {
                        TextField("원", text: text(for: currency))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityLabel("\(name)에 몇 원")
                    }
                }
                Text("환율은 저절로 바뀌지 않아요. 적은 환율로 요약의 외화를 원화로 바꿔 더해요.")
                    .font(.footnote)
                    .foregroundStyle(Color.supporting)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .navigationTitle("환율")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func text(for currency: Currency) -> Binding<String> {
        Binding {
            texts[currency] ?? rates.text(for: currency, locale: locale)
        } set: {
            texts[currency] = $0
            rates.set($0, for: currency, locale: locale)
        }
    }
}

struct WonTotalLink: View {
    @Environment(\.locale) private var locale
    @AppStorage(WonRates.key) private var rates = WonRates()
    let totals: [Money]

    var body: some View {
        if totals.contains(where: { $0.currency != .krw }) {
            NavigationLink {
                WonRatesView()
            } label: {
                if let total = rates.total(of: totals) {
                    Text("원화로 합치면 약 \(total.formatted(locale: locale))")
                } else {
                    Text("환율을 적고 원화로 합쳐 보기")
                }
            }
        }
    }
}
