import Foundation

struct NoteLink: Equatable, Identifiable, Sendable {
    let url: URL
    let host: String
    let path: String

    var id: URL { url }

    private static let address: NSRegularExpression? = {
        let label = #"[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?"#
        let endings = "com|net|org|kr|jp|io|co|me|tv|app|dev|ai|shop|store|us|uk|eu|info|link|page|site|xyz"
        let written = #"https?://(?:\#(label)\.)+[a-z]{2,}"#
        let bare = #"www\.(?:\#(label)\.)+[a-z]{2,}|(?:\#(label)\.)+(?:\#(endings))"#
        let hostEnd = #"(?!\.?[a-z0-9-])(?![^\s/?#]*@)(?::[0-9]{1,5}(?![0-9]))?"#
        let rest = #"(?:[/?#][^\s<>"“”]*)?"#
        return try? NSRegularExpression(
            pattern: "(?<![a-z0-9@./_-])(?:\(written)|\(bare))\(hostEnd)\(rest)",
            options: .caseInsensitive
        )
    }()

    static func all(in note: String) -> [NoteLink] {
        let matches = address?.matches(in: note, range: NSRange(note.startIndex..., in: note)) ?? []
        return matches
            .compactMap { Range($0.range, in: note) }
            .compactMap { NoteLink(trimmed(note[$0])) }
            .reduce(into: []) { links, link in
                if !links.contains(link) { links.append(link) }
            }
    }

    private init?(_ text: String) {
        let hasScheme = ["http://", "https://"].contains { text.lowercased().hasPrefix($0) }
        guard
            let url = URL(string: hasScheme ? text : "https://\(text)"),
            let host = url.host()?.lowercased()
        else { return nil }
        self.url = url
        self.host = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        let path = url.path(percentEncoded: false)
        let query = url.query(percentEncoded: false).map { "?\($0)" } ?? ""
        self.path = (path == "/" ? "" : path) + query
    }

    private static func trimmed(_ match: Substring) -> String {
        var text = String(match)
        while let shorter = withoutLastMark(text) ?? withoutParticle(text) {
            text = shorter
        }
        return text
    }

    private static func withoutLastMark(_ text: String) -> String? {
        guard let last = text.last else { return nil }
        let isExtra = switch last {
        case ")": count(of: ")", in: text) > count(of: "(", in: text)
        case "]": count(of: "]", in: text) > count(of: "[", in: text)
        default: ".,;:!?'’」』…·".contains(last)
        }
        return isExtra ? String(text.dropLast()) : nil
    }

    private static func count(of mark: Character, in text: String) -> Int {
        text.filter { $0 == mark }.count
    }

    private static func withoutParticle(_ text: String) -> String? {
        let particles = ["에서", "으로", "에", "로", "을", "를", "은", "는", "이", "가", "와", "과", "의", "도"]
        for particle in particles where text.hasSuffix(particle) {
            let word = text.dropLast(particle.count)
            if let last = word.last, last == ")" || last.isASCII && (last.isLetter || last.isNumber) {
                return String(word)
            }
        }
        return nil
    }
}
