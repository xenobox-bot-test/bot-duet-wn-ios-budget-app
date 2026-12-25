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
        let dated = elements
            .map { (date: date($0), element: $0) }
            .sorted { $0.date > $1.date }
        var months: [(interval: DateInterval, elements: [Element])] = []
        for (date, element) in dated {
            if let last = months.last, date >= last.interval.start {
                months[months.count - 1].elements.append(element)
            } else {
                let interval = calendar.dateInterval(of: .month, for: date)
                    ?? DateInterval(start: date, duration: 0)
                months.append((interval, [element]))
            }
        }
        return months.map { MonthSection(month: $0.interval.start, elements: $0.elements) }
    }
}
