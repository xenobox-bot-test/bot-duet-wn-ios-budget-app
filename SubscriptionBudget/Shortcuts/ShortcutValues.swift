import AppIntents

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
