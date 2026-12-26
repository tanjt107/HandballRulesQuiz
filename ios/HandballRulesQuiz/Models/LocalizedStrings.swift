import Foundation

struct LocalizedStrings: Codable, Sendable {
    let appTitle: String
    let settingsTitle: String
    let done: String
    let languageSection: String
    let languageLabel: String
    let questionPoolSection: String
    let selectedRulesLabel: String
    let ruleSelectionTitle: String
    let selectAll: String
    let clearAll: String
    let selectAtLeastOneRuleHint: String
    let selectedRulesAllFormat: String
    let selectedRulesSubsetFormat: String
    let ruleSelectionFooterFormat: String
    let ruleProgressSubtitleFormat: String
    let sessionSection: String
    let completedLabel: String
    let remainingLabel: String
    let totalLabel: String
    let resetButton: String
    let resetAlertTitle: String
    let resetAlertMessage: String
    let cancel: String
    let confirmReset: String
    let aboutSection: String
    let rulesVersionLabel: String
    let rulesVersionValue: String
    let disclaimerFooter: String
    let submit: String
    let completeAndNext: String
    let keepInPool: String
    let nextQuestion: String
    let correctHeadline: String
    let incorrectHeadline: String
    let correctAnswersPrefix: String
    let ruleReferencesTitle: String
    let tapRuleToReadHint: String
    let ruleNotFoundTitle: String
    let badgeMissed: String
    let badgeWrong: String
    let badgeCorrect: String
    let allDoneTitle: String
    let allDoneSubtitleFormat: String
    let startOver: String
    let progressSummaryFormat: String
    let loadErrorTitle: String

    func selectedRulesSummary(selectedCount: Int, totalRules: Int, questionCount: Int) -> String {
        selectedCount >= totalRules
            ? format(selectedRulesAllFormat, ["total": totalRules])
            : format(selectedRulesSubsetFormat, ["selected": selectedCount, "total": totalRules, "count": questionCount])
    }

    func ruleSelectionFooter(selectedCount: Int, totalRules: Int, questionCount: Int) -> String {
        format(ruleSelectionFooterFormat, ["selected": selectedCount, "total": totalRules, "count": questionCount])
    }

    func ruleProgressSubtitle(completed: Int, total: Int) -> String {
        format(ruleProgressSubtitleFormat, ["completed": completed, "total": total])
    }

    func allDoneSubtitle(total: Int) -> String {
        format(allDoneSubtitleFormat, ["total": total])
    }

    func progressSummary(completed: Int, total: Int, remaining: Int) -> String {
        format(progressSummaryFormat, ["completed": completed, "total": total, "remaining": remaining])
    }

    private func format(_ template: String, _ values: [String: Int]) -> String {
        values.reduce(template) { result, pair in
            result.replacingOccurrences(of: "{\(pair.key)}", with: "\(pair.value)")
        }
    }
}
