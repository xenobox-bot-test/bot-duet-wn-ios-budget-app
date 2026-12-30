import Foundation

extension ExpenseDraft {
    mutating func takeOffRefund(_ text: String, locale: Locale = .current) -> Bool {
        guard
            let paid = AmountParser.parse(amountText, currency: currency, locale: locale),
            let refund = AmountParser.parse(text, currency: currency, locale: locale),
            refund.minorUnits > 0, refund.minorUnits < paid.minorUnits
        else { return false }
        fillAmount(Money(minorUnits: paid.minorUnits - refund.minorUnits, currency: currency), locale: locale)
        let record = "환불 \(refund.formatted(locale: locale))"
        let written = note.trimmingCharacters(in: .whitespacesAndNewlines)
        note = written.isEmpty ? record : "\(written)\n\(record)"
        return true
    }
}
