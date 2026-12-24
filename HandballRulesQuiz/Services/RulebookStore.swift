import Foundation

struct RulebookDocument: Codable, Sendable {
    let language: String
    let edition: String
    let entries: [String: RulebookEntry]
}

struct RulebookEntry: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let sectionTitle: String
    let paragraphs: [String]
}

enum HighlightTarget: Hashable, Sendable {
    case subItem(String)
    case comment
    case note
    case paragraph(Int)
}

struct ResolvedRuleReference: Identifiable, Hashable, Sendable {
    let id: String
    let rawReference: String
    let displayLabel: String
    let entryIDs: [String]
    let highlightTarget: HighlightTarget?
}

final class RulebookStore {
    private let bundle: Bundle
    private var cache: [AppLanguage: RulebookDocument] = [:]

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    func document(for language: AppLanguage) -> RulebookDocument? {
        if let cached = cache[language] {
            return cached
        }
        let resourceName = language == .zhHK ? "Rulebook_Zh_hk" : "Rulebook_En"
        guard let url = resolveURL(resourceName: resourceName),
              let data = try? Data(contentsOf: url),
              let doc = try? JSONDecoder().decode(RulebookDocument.self, from: data) else {
            return nil
        }
        cache[language] = doc
        return doc
    }

    func entries(for reference: ResolvedRuleReference, language: AppLanguage) -> [RulebookEntry] {
        guard let doc = document(for: language) else { return [] }
        var seen = Set<String>()
        return reference.entryIDs.compactMap { id in
            guard seen.insert(id).inserted else { return nil }
            return doc.entries[id]
        }
    }

    private func resolveURL(resourceName: String) -> URL? {
        bundle.url(forResource: resourceName, withExtension: "json")
            ?? bundle.url(forResource: resourceName, withExtension: "json", subdirectory: "Rulebook")
    }
}

enum RuleReferenceResolver {
    private static let standaloneModifiers: Set<String> = [
        "comment", "comments", "note",
        "first paragraph", "second paragraph", "2nd paragraph",
        "paragraph 3", "paragraph 10",
    ]

    private static let exactOverrides: [String: ([String], HighlightTarget?)] = [
        "4:11 – clarification 8": (["4:11", "clarification:8"], nil),
        "4:11 - clarification 8": (["4:11", "clarification:8"], nil),
        "12:1 – hand signals": (["12:1", "hand_signals"], nil),
        "12:1 - hand signals": (["12:1", "hand_signals"], nil),
        "16:6b 16:9c": (["16:6", "16:9"], .subItem("b")),
        "8:11a and guideline": (["8:11", "guideline:8:11a"], .subItem("a")),
        "8:5 comments and guideline": (["8:5", "guideline:8:5"], .comment),
        "4:9 guidelines": (["4:9", "guideline:4:9:equipment", "guideline:4:9:glue"], nil),
        "clarification": (["clarification:6"], nil),
        "clarification 2 and 8": (["clarification:2", "clarification:8"], nil),
        "clarification 3 and 4": (["clarification:3", "clarification:4"], nil),
        "clarification 4.b.2": (["clarification:4:B:2"], nil),
        "clarification 4.b.3": (["clarification:4:B:3"], nil),
        "clarification 4.c": (["clarification:4:C"], nil),
        "clarification 7b": (["clarification:7:B"], nil),
    ]

    private static let clarificationRegex = try! NSRegularExpression(pattern: #"^clarification(?:\s+no\.)?\s+(\d+)([a-z])?$"#)
    private static let clauseRangeRegex = try! NSRegularExpression(pattern: #"^(\d+):(\d+)-(\d+)$"#)
    private static let letterRangeRegex = try! NSRegularExpression(pattern: #"^(\d+):(\d+)[a-z]-[a-z]$"#)
    private static let singleClauseRegex = try! NSRegularExpression(pattern: #"^(\d+):(\d+)([a-z])?(.*)$"#)
    private static let romanRegex = try! NSRegularExpression(pattern: #"\((i+|iv)\)"#)
    private static let paragraphNumRegex = try! NSRegularExpression(pattern: #"paragraph\s+(\d+)"#)
    private static let digitsRegex = try! NSRegularExpression(pattern: #"\d+"#)

    static func resolveAll(_ rawRefs: [String], language: AppLanguage) -> [ResolvedRuleReference] {
        var merged: [(raw: String, modifier: String?)] = []
        for raw in rawRefs {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if standaloneModifiers.contains(trimmed.lowercased()), let last = merged.popLast() {
                let combinedMod = last.modifier.map { "\($0), \(trimmed)" } ?? trimmed
                merged.append((raw: last.raw, modifier: combinedMod))
            } else {
                merged.append((raw: trimmed, modifier: nil))
            }
        }

        let contextRefs = rawRefs.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        return merged.enumerated().map { index, item in
            let combinedRaw = item.modifier.map { "\(item.raw) \($0)" } ?? item.raw
            let display = formatDisplayLabel(raw: item.raw, modifier: item.modifier, language: language)
            let (entryIDs, highlight) = resolveSingle(
                raw: item.raw,
                modifier: item.modifier,
                contextRefs: contextRefs
            )
            return ResolvedRuleReference(
                id: "\(index)-\(combinedRaw)",
                rawReference: combinedRaw,
                displayLabel: display,
                entryIDs: entryIDs,
                highlightTarget: highlight
            )
        }
    }

    private static func formatDisplayLabel(raw: String, modifier: String?, language: AppLanguage) -> String {
        let base = RuleReferenceLocalizer.format(raw, language: language)
        let cleanBase = base.hasSuffix(":") ? String(base.dropLast()) : base
        guard let modifier else { return cleanBase }

        let modLocalized = RuleReferenceLocalizer.format(modifier, language: language)
        return language == .zhHK ? "\(cleanBase)（\(modLocalized)）" : "\(cleanBase) (\(modLocalized))"
    }

    private static func resolveSingle(
        raw: String,
        modifier: String?,
        contextRefs: [String]
    ) -> ([String], HighlightTarget?) {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: ":"))
        let lower = cleaned.lowercased()
        let modifierHighlight = parseModifierHighlight(modifier)

        if lower.contains("electronic team time-out") || lower.contains("electronic team time out") {
            return (["external:etto"], nil)
        }
        if lower.contains("video replay") {
            return (["external:vr"], nil)
        }
        if lower.contains("protective equipment") {
            return (["external:protective"], nil)
        }
        if lower.contains("appendix 1") {
            return (["appendix:1"], nil)
        }
        if let override = exactOverrides[lower] {
            return (override.0, modifierHighlight ?? override.1)
        }
        if lower.hasPrefix("in connection with ") {
            let tail = String(cleaned.dropFirst("in connection with ".count))
            return resolveSingle(raw: tail, modifier: modifier, contextRefs: contextRefs)
        }
        if lower.hasPrefix("substitution area regulations") {
            let nums = extractNumbers(from: cleaned)
            return (nums.isEmpty ? (1...6).map { "sar:\($0)" } : nums.map { "sar:\($0)" }, nil)
        }
        if let match = captureGroups(clarificationRegex, in: lower) {
            let sub = match[2].isEmpty ? nil : match[2]
            return (["clarification:\(match[1])"], modifierHighlight ?? sub.map { .subItem($0) })
        }
        if lower.contains("guideline") {
            if lower.contains("13:2") { return (["guideline:13:2"], nil) }
            if lower.contains("8:11a") { return (["guideline:8:11a"], nil) }
            if lower.contains("6:8") { return (["guideline:6:8"], nil) }
            return (resolveContextualGuidelines(contextRefs: contextRefs), nil)
        }

        let normLower = cleaned
            .replacingOccurrences(of: #"^(\d+)\.(\d+)"#, with: "$1:$2", options: .regularExpression)
            .lowercased()

        if let match = captureGroups(clauseRangeRegex, in: normLower),
           let start = Int(match[2]),
           let end = Int(match[3]),
           start <= end {
            return ((start...end).map { "\(match[1]):\($0)" }, modifierHighlight)
        }
        if let match = captureGroups(letterRangeRegex, in: normLower) {
            return (["\(match[1]):\(match[2])"], modifierHighlight)
        }
        if let match = captureGroups(singleClauseRegex, in: normLower) {
            let baseID = "\(match[1]):\(match[2])"
            let letter = match[3]
            let remainder = match[4].trimmingCharacters(in: .whitespacesAndNewlines)

            let highlight = modifierHighlight ?? inferInlineHighlight(
                baseID: baseID,
                letter: letter,
                remainder: remainder
            )
            return ([baseID], highlight)
        }

        return ([], nil)
    }

    private static func inferInlineHighlight(baseID: String, letter: String, remainder: String) -> HighlightTarget? {
        if remainder.contains("comment") { return .comment }
        if remainder.contains("note") { return .note }
        if remainder.contains("third paragraph") || remainder.contains("3rd paragraph") { return .paragraph(3) }
        if remainder.contains("second paragraph") || remainder.contains("2nd paragraph") { return .paragraph(2) }
        if remainder.contains("first paragraph") || remainder.contains("1st paragraph") { return .paragraph(1) }
        if let roman = captureGroups(romanRegex, in: remainder) { return .subItem(roman[1]) }
        if !letter.isEmpty, !(baseID == "8:9" && letter == "f") { return .subItem(letter) }
        return nil
    }

    private static func resolveContextualGuidelines(contextRefs: [String]) -> [String] {
        let joined = contextRefs.joined(separator: " ").lowercased()
        var ids: [String] = []

        if joined.contains("8:11a") {
            ids.append(contentsOf: ["guideline:8:11a", "guideline:8:11"])
        }
        if joined.contains("8:11b") {
            ids.append(contentsOf: ["guideline:8:11b:advantage", "guideline:8:11b:dq", "guideline:8:11"])
        }
        if joined.contains("clarification 6c") || (joined.contains("14:1") && joined.contains("6c")) {
            ids.append("guideline:14:1")
        }
        if joined.contains("8:5 comment") || (joined.contains("8:5") && !joined.contains("8:11b")) {
            ids.append("guideline:8:5")
        }
        if joined.contains("4:7") && joined.contains("4:8") {
            ids.append("guideline:4:7-8")
        }
        if joined.contains("4:9") {
            ids.append(contentsOf: ["guideline:4:9:equipment", "guideline:4:9:glue"])
        }
        if joined.contains("4:7") && !joined.contains("4:8") && !joined.contains("4:9") {
            ids.append("guideline:4:7-8")
        }
        if joined.contains("13:2") { ids.append("guideline:13:2") }
        if joined.contains("6:8") { ids.append("guideline:6:8") }
        if joined.contains("16:8") { ids.append("guideline:16:8") }

        if ids.isEmpty { ids.append("guideline:14:1") }

        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }
    }

    private static func parseModifierHighlight(_ modifier: String?) -> HighlightTarget? {
        guard let mod = modifier?.lowercased() else { return nil }
        if mod.contains("comment") { return .comment }
        if mod.contains("note") { return .note }
        if mod.contains("first") || mod.contains("1st") { return .paragraph(1) }
        if mod.contains("second") || mod.contains("2nd") { return .paragraph(2) }
        if mod.contains("third") || mod.contains("3rd") { return .paragraph(3) }
        if let match = captureGroups(paragraphNumRegex, in: mod), let n = Int(match[1]) {
            return .paragraph(n)
        }
        return nil
    }

    private static func extractNumbers(from text: String) -> [String] {
        let range = NSRange(text.startIndex..., in: text)
        return digitsRegex.matches(in: text, range: range).compactMap { match in
            Range(match.range, in: text).map { String(text[$0]) }
        }
    }

    private static func captureGroups(_ regex: NSRegularExpression, in text: String) -> [String]? {
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range) else { return nil }
        return (0..<match.numberOfRanges).map { idx in
            let r = match.range(at: idx)
            guard r.location != NSNotFound, let swiftRange = Range(r, in: text) else { return "" }
            return String(text[swiftRange])
        }
    }
}
