import AppIntents
import Foundation

extension SpendingCategory: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "분류"
    static let caseDisplayRepresentations: [SpendingCategory: DisplayRepresentation] = [
        .food: "식비",
        .housing: "주거",
        .transport: "교통",
        .entertainment: "여가",
        .productivity: "업무",
        .health: "건강",
        .other: "기타"
    ]
}

extension Currency: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "통화"
    static let caseDisplayRepresentations: [Currency: DisplayRepresentation] = [
        .krw: "KRW",
        .usd: "USD",
        .eur: "EUR",
        .jpy: "JPY"
    ]
}

extension ExpenseDraftError: CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource { "\(message)" }
}

extension BudgetStatus {
    func sentence(for scope: BudgetScope, locale: Locale) -> String {
        let amount = difference.formatted(locale: locale)
        return level == .exceeded
            ? "\(scope.displayName) 예산을 \(amount) 넘었어요."
            : "\(scope.displayName) 예산은 \(amount) 남았어요."
    }
}
