import Foundation

struct InstalmentTitle: Equatable, Sendable {
    let name: String
    let part: String

    init(_ title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            let space = trimmed.lastIndex(of: " "),
            Self.isPart(trimmed[trimmed.index(after: space)...])
        else {
            name = trimmed
            part = ""
            return
        }
        name = trimmed[..<space].trimmingCharacters(in: .whitespaces)
        part = String(trimmed[space...])
    }

    private static func isPart(_ text: Substring) -> Bool {
        let numbers = text.split(separator: "/", omittingEmptySubsequences: false).map { Int($0) }
        guard numbers.count == 2, let number = numbers[0], let count = numbers[1] else { return false }
        return (2...36).contains(count) && (1...count).contains(number)
    }
}
