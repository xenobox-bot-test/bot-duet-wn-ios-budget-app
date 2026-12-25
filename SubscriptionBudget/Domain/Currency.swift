import Foundation

enum Currency: String, CaseIterable, Codable, Hashable, Sendable {
    case krw = "KRW"
    case usd = "USD"
    case eur = "EUR"
    case jpy = "JPY"

    var fractionDigits: Int {
        switch self {
        case .krw, .jpy: 0
        case .usd, .eur: 2
        }
    }
}
