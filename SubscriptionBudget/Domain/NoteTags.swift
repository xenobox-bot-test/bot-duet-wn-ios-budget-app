import Foundation

enum NoteTags {
    static func tags(in note: String) -> [String] {
        note.split(whereSeparator: \.isWhitespace).compactMap { word in
            guard word.first == "#" || word.first == "＃" else { return nil }
            let name = word.dropFirst().prefix { $0.isLetter || $0.isNumber || $0 == "_" }
            return name.isEmpty ? nil : "#\(name)"
        }
    }

    static func tag(named text: String) -> String? {
        let name = text.filter { !$0.isWhitespace }.drop { $0 == "#" || $0 == "＃" }
        return tags(in: "#\(name)").first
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

    static func recent(in notes: [String]) -> [String] {
        var seen: Set<String> = []
        return notes.flatMap(tags).filter { seen.insert(key(of: $0)).inserted }
    }

    static func suggestions(for note: String, from recent: [String], limit: Int = 5) -> [String] {
        let written = Set(tags(in: note).map(key))
        let typed = unfinishedTag(in: note, known: recent).map { key(of: $0) } ?? ""
        return Array(
            recent.filter { key(of: $0).hasPrefix(typed) && !written.contains(key(of: $0)) }.prefix(limit)
        )
    }

    static func adding(_ tag: String, to note: String, known recent: [String]) -> String {
        if let typed = unfinishedTag(in: note, known: recent), key(of: tag).hasPrefix(key(of: typed)) {
            return "\(note.dropLast(typed.count))\(tag) "
        }
        let needsSpace = note.last.map { !$0.isWhitespace } ?? false
        return "\(note)\(needsSpace ? " " : "")\(tag) "
    }

    private static func unfinishedTag(in note: String, known recent: [String]) -> String? {
        guard
            note.last?.isWhitespace == false,
            let word = note.split(whereSeparator: \.isWhitespace).last,
            word.first == "#" || word.first == "＃",
            word.dropFirst().allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" })
        else { return nil }
        let typed = String(word)
        return recent.contains { key(of: $0) == key(of: typed) } ? nil : typed
    }

    private static func key(of tag: String) -> String {
        tag.folding(options: [.caseInsensitive, .widthInsensitive], locale: nil)
            .precomposedStringWithCanonicalMapping
    }
}
