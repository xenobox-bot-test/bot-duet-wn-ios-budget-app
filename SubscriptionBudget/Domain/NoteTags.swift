import Foundation

enum NoteTags {
    static func tags(in note: String) -> [String] {
        note.split(whereSeparator: \.isWhitespace).compactMap { word in
            guard word.first == "#" || word.first == "＃" else { return nil }
            let name = word.dropFirst().prefix { $0.isLetter || $0.isNumber || $0 == "_" }
            return name.isEmpty ? nil : "#\(name)"
        }
    }

    static func distinct(in notes: [String]) -> [String] {
        var names: [String: String] = [:]
        for tag in notes.flatMap(tags) where names[key(of: tag)] == nil {
            names[key(of: tag)] = tag
        }
        return names.values.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    static func contains(_ tag: String, in note: String) -> Bool {
        let wanted = key(of: tag)
        return tags(in: note).contains { key(of: $0) == wanted }
    }

    private static func key(of tag: String) -> String {
        tag.folding(options: [.caseInsensitive, .widthInsensitive], locale: nil)
            .precomposedStringWithCanonicalMapping
    }
}
