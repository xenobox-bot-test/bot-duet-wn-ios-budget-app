import CoreTransferable
import Foundation
import UniformTypeIdentifiers

struct ReceiptFile: Equatable, Transferable {
    let name: String
    let photo: Data

    init(title: String, spentAt: Date, photo: Data, calendar: Calendar) {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month, .day], from: spentAt)
        let day = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: CharacterSet(charactersIn: "/\\:\n"))
            .joined(separator: "-")
        name = "\(day) \(title.isEmpty ? "영수증" : title)"
        self.photo = photo
    }

    private init(name: String, photo: Data) {
        self.name = name
        self.photo = photo
    }

    static func files(of expenses: [Expense], calendar: Calendar) -> [ReceiptFile] {
        var counts: [String: Int] = [:]
        return expenses.compactMap { expense in
            guard let photo = expense.receipt else { return nil }
            let file = ReceiptFile(
                title: expense.title,
                spentAt: expense.spentDate(in: calendar),
                photo: photo,
                calendar: calendar
            )
            let count = counts[file.name, default: 0] + 1
            counts[file.name] = count
            return count == 1 ? file : ReceiptFile(name: "\(file.name) (\(count))", photo: photo)
        }
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .jpeg) { $0.photo }
            .suggestedFileName { "\($0.name).jpg" }
    }
}
