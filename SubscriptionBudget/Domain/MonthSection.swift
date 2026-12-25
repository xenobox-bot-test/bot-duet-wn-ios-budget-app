import Foundation

struct MonthSection<Element>: Identifiable {
    let month: Date
    let elements: [Element]

    var id: Date { month }

    static func group(
        _ elements: [Element],
        by date: (Element) -> Date,
        calendar: Calendar
    ) -> [MonthSection] {
        let grouped = Dictionary(grouping: elements) { element in
            calendar.dateInterval(of: .month, for: date(element))?.start ?? date(element)
        }
        return grouped
            .map { month, elements in
                MonthSection(month: month, elements: elements.sorted { date($0) > date($1) })
            }
            .sorted { $0.month > $1.month }
    }
}
