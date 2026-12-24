import Foundation

enum AppLanguage: String, CaseIterable, Codable, Identifiable {
    case zhHK = "zh_hk"
    case en = "en"

    var id: String { rawValue }

    var folderName: String {
        switch self {
        case .zhHK: return "Zh_hk"
        case .en: return "En"
        }
    }

    var displayName: String {
        switch self {
        case .zhHK: return "繁體中文（香港）"
        case .en: return "English"
        }
    }
}

struct RuleFile: Codable, Sendable {
    let ruleNumber: String
    let name: String
    let questions: [RawQuestion]

    enum CodingKeys: String, CodingKey {
        case ruleNumber = "RuleNumber"
        case name = "Name"
        case questions = "Questions"
    }
}

struct RawQuestion: Codable, Sendable {
    let questionNumber: String
    let phrase: String
    let answers: [AnswerOption]
    let ruleReferences: [String]

    enum CodingKeys: String, CodingKey {
        case questionNumber = "QuestionNumber"
        case phrase = "Phrase"
        case answers = "Answers"
        case ruleReferences = "RuleReferences"
    }
}

struct AnswerOption: Codable, Hashable, Identifiable, Sendable {
    let answerNumber: String
    let phrase: String
    let isCorrect: Bool

    var id: String { answerNumber }

    enum CodingKeys: String, CodingKey {
        case answerNumber = "AnswerNumber"
        case phrase = "Phrase"
        case isCorrect = "Correct"
    }
}

struct RuleCategory: Identifiable, Hashable, Sendable {
    let ruleNumber: String
    let name: String
    let questionIDs: [String]

    var id: String { ruleNumber }
    var totalCount: Int { questionIDs.count }

    func formattedTitle(for language: AppLanguage) -> String {
        QuizQuestion.formatRuleHeader(ruleNumber: ruleNumber, ruleName: name, language: language)
    }
}

struct QuizQuestion: Identifiable, Hashable, Sendable {
    let id: String // QuestionNumber, e.g. "8.50" or "SAR1"
    let ruleNumber: String
    let ruleName: String
    let phrase: String
    let answers: [AnswerOption]
    let ruleReferences: [String]

    var correctAnswerIDs: Set<String> {
        Set(answers.filter(\.isCorrect).map(\.answerNumber))
    }

    func formattedRuleHeader(for language: AppLanguage) -> String {
        Self.formatRuleHeader(ruleNumber: ruleNumber, ruleName: ruleName, language: language)
    }

    static func formatRuleHeader(ruleNumber: String, ruleName: String, language: AppLanguage) -> String {
        switch language {
        case .zhHK:
            if ruleNumber == "SAR" {
                return ruleName
            }
            return "第\(chineseRuleNumber(ruleNumber))條 · \(ruleName)"
        case .en:
            if ruleNumber == "SAR" {
                return ruleName
            }
            return "Rule \(ruleNumber) · \(ruleName)"
        }
    }

    private static func chineseRuleNumber(_ num: String) -> String {
        let map: [String: String] = [
            "1": "一", "2": "二", "3": "三", "4": "四", "5": "五",
            "6": "六", "7": "七", "8": "八", "9": "九", "10": "十",
            "11": "十一", "12": "十二", "13": "十三", "14": "十四",
            "15": "十五", "16": "十六", "17": "十七", "18": "十八",
        ]
        return map[num] ?? num
    }
}

enum OptionFeedbackState {
    case neutral
    case selected
    case correctSelected
    case missedCorrect
    case wrongSelected
    case dimmedIncorrect
}

struct SubmissionResult: Equatable {
    let selectedIDs: Set<String>
    let correctIDs: Set<String>

    var isFullyCorrect: Bool {
        selectedIDs == correctIDs
    }

    func state(for option: AnswerOption) -> OptionFeedbackState {
        let wasSelected = selectedIDs.contains(option.answerNumber)
        switch (option.isCorrect, wasSelected) {
        case (true, true): return .correctSelected
        case (true, false): return .missedCorrect
        case (false, true): return .wrongSelected
        case (false, false): return .dimmedIncorrect
        }
    }
}
