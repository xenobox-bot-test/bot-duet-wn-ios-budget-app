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
        var starts: [Date] = []
        var months: [[Element]] = []
        for (date, element) in dated {
            if starts.last.map({ date < $0 }) ?? true {
                starts.append(calendar.dateInterval(of: .month, for: date)?.start ?? date)
                months.append([])
            }
            months[months.count - 1].append(element)
        }
        return zip(starts, months).map { MonthSection(month: $0, elements: $1) }
    }
}
