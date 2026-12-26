import Foundation

struct SummaryMessage {
    let summary: MonthlySummary
    let month: Date
    let calendar: Calendar
    let locale: Locale

    var text: String? {
        guard !summary.totals.isEmpty else { return nil }
        let totals = [
            ("전체", summary.totals),
            ("지출", summary.expenseTotals),
            ("구독 결제", summary.subscriptionTotals)
        ]
        let categories = summary.categories.map { ($0.category.displayName, $0.totals) }
        return ["\(title) 가계부", lines(totals), lines(categories)].joined(separator: "\n\n")
    }

    private var title: String {
        month.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
                .year().month(.wide)
        )
    }

    private func lines(_ rows: [(String, [Money])]) -> String {
        rows
            .filter { !$0.1.isEmpty }
            .map { "\($0.0): \($0.1.formattedList(locale: locale))" }
            .joined(separator: "\n")
    }
}
