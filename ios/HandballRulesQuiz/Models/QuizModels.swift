import Foundation

enum AppLanguage: String, CaseIterable, Codable, Identifiable, Sendable {
    case zhHK = "zh_hk"
    case en = "en"

    var id: String { rawValue }

    var bundleResourceName: String {
        switch self {
        case .zhHK: return "bundle_zh_hk"
        case .en: return "bundle_en"
        }
    }

    var displayName: String {
        switch self {
        case .zhHK: return "繁體中文（香港）"
        case .en: return "English"
        }
    }
}

struct QuizDataBundle: Codable, Sendable {
    let language: String
    let edition: String
    let strings: LocalizedStrings
    let rules: [RuleCategory]
    let questions: [QuizQuestion]
    let rulebook: [String: RulebookEntry]
}

struct RulebookEntry: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let sectionTitle: String
    let paragraphs: [String]
}

struct ResolvedRuleReference: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let rawReference: String
    let displayLabel: String
    let entryIDs: [String]
    let highlights: [String: [Int]]?
}

struct AnswerOption: Codable, Hashable, Identifiable, Sendable {
    let answerNumber: String
    let phrase: String
    let isCorrect: Bool

    var id: String { answerNumber }
}

struct RuleCategory: Codable, Identifiable, Hashable, Sendable {
    let ruleNumber: String
    let name: String
    let formattedTitle: String
    let questionIDs: [String]

    var id: String { ruleNumber }
    var totalCount: Int { questionIDs.count }
}

struct QuizQuestion: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let ruleNumber: String
    let ruleName: String
    let formattedRuleHeader: String
    let phrase: String
    let answers: [AnswerOption]
    let ruleReferences: [ResolvedRuleReference]

    var correctAnswerIDs: Set<String> {
        Set(answers.filter(\.isCorrect).map(\.answerNumber))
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
