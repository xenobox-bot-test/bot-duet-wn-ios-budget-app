import Foundation

struct SummaryMessage {
    let text: String?

    init(summary: MonthlySummary, month: Date, calendar: Calendar, locale: Locale) {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        text = Self.text(
            title: "\(month.formatted(style.year().month(.wide))) 가계부",
            sections: [
                [
                    ("전체", summary.totals),
                    ("지출", summary.expenseTotals),
                    ("구독 결제", summary.subscriptionTotals)
                ],
                summary.categories.largestFirst().map { ($0.category.displayName, $0.totals) }
            ],
            locale: locale
        )
    }

    init(summary: YearSummary, year: Date, today: Date, calendar: Calendar, locale: Locale) {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        let isCurrent = calendar.isDate(year, equalTo: today, toGranularity: .year)
        let end = isCurrent ? " (\(today.formatted(style.month().day()))까지)" : ""
        text = Self.text(
            title: "\(year.formatted(style.year())) 가계부\(end)",
            sections: [
                [
                    ("전체", summary.totals),
                    ("지출", summary.expenseTotals),
                    ("구독 결제", summary.subscriptionTotals)
                ],
                summary.categories.largestFirst().map { ($0.category.displayName, $0.totals) },
                summary.months.map { ($0.start.formatted(style.month()), $0.totals) }
            ],
            locale: locale
        )
    }

    private static func text(
        title: String,
        sections: [[(name: String, amounts: [Money])]],
        locale: Locale
    ) -> String? {
        let texts = sections
            .map { rows in
                rows
                    .filter { !$0.amounts.isEmpty }
                    .map { "\($0.name): \($0.amounts.formattedList(locale: locale))" }
                    .joined(separator: "\n")
            }
            .filter { !$0.isEmpty }
        return texts.isEmpty ? nil : ([title] + texts).joined(separator: "\n\n")
    }
}
