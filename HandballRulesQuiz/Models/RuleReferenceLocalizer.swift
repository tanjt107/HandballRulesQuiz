import Foundation

enum RuleReferenceLocalizer {
    private static let compiledRules: [(regex: NSRegularExpression, replacement: String)] = {
        let pairs: [(String, String)] = [
            (#"Appendix 1\s*\(Training [Ss]upport\s*[“"']Passive [Pp]lay[”"']\)"#, "附錄 1（「消極比賽」練習指引）"),
            (#"Regulations on Protective Equipment and Accessories"#, "防護裝備及配備規則"),
            (#"Electronic Team Time-[Oo]ut Regulations"#, "電子隊暫停規則"),
            (#"Substitution Area Regulations"#, "替補區規則"),
            (#"Video Replay Regulations"#, "視像重播規則"),
            (#"New Guideline"#, "指引及闡釋"),
            (#"[Gg]uideline\s+rule\s+"#, "指引及闡釋 規則 "),
            (#"[Gg]uidelines\b"#, "指引及闡釋"),
            (#"[Gg]uideline\b"#, "指引及闡釋"),
            (#"[Cc]larification\s+no\.\s*"#, "規則註釋 "),
            (#"[Cc]larifications?\b"#, "規則註釋"),
            (#"Hand signals?"#, "手號"),
            (#"in connection with\b"#, "聯同"),
            (#"\b2nd [Pp]aragraph\b"#, "第 2 段"),
            (#"\bsecond paragraph\b"#, "第 2 段"),
            (#"\bfirst paragraph\b"#, "第 1 段"),
            (#"\bthird paragraph\b"#, "第 3 段"),
            (#"\bparagraph\s+(\d+)\b"#, "第 $1 段"),
            (#"\b[Cc]omments?\b"#, "註釋"),
            (#"\bnote\b"#, "附註"),
            (#"\band\b"#, "及"),
        ]
        return pairs.compactMap { pattern, replacement in
            (try? NSRegularExpression(pattern: pattern)).map { ($0, replacement) }
        }
    }()

    static func format(_ reference: String, language: AppLanguage) -> String {
        switch language {
        case .en:
            return reference.trimmingCharacters(in: .whitespacesAndNewlines)
        case .zhHK:
            return localizeToZhHK(reference)
        }
    }

    static func format(_ references: [String], language: AppLanguage) -> [String] {
        references.map { format($0, language: language) }
    }

    static func localizeToZhHK(_ ref: String) -> String {
        var result = ref.trimmingCharacters(in: .whitespacesAndNewlines)
        for (regex, replacement) in compiledRules {
            let range = NSRange(result.startIndex..<result.endIndex, in: result)
            result = regex.stringByReplacingMatches(in: result, options: [], range: range, withTemplate: replacement)
        }
        return result.replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: .whitespaces)
    }
}
