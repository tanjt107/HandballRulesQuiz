import Foundation
import Observation

@MainActor
@Observable
final class QuizViewModel {
    private let loader: QuestionBankLoader
    private let store: SessionStore
    private let rulebookStore: RulebookStore

    private(set) var language: AppLanguage = .zhHK
    private(set) var allQuestionsByID: [String: QuizQuestion] = [:]
    private(set) var allQuestionIDs: [String] = []
    private(set) var ruleCategories: [RuleCategory] = []
    private(set) var selectedRuleNumbers: Set<String> = []
    private(set) var completedQuestionIDs: Set<String> = []
    private(set) var totalCount: Int = 0
    private(set) var remainingIDs: Set<String> = []
    private(set) var currentQuestionID: String?
    private(set) var loadErrorMessage: String?

    var selectedAnswerIDs: Set<String> = []
    private(set) var submissionResult: SubmissionResult?

    var strings: LocalizedStrings { LocalizedStrings(language: language) }
    var remainingCount: Int { remainingIDs.count }
    var completedCount: Int { max(0, totalCount - remainingCount) }
    var globalCompletedCount: Int { completedQuestionIDs.count }
    var progressFraction: Double {
        guard totalCount > 0 else { return 0 }
        return Double(completedCount) / Double(totalCount)
    }

    var currentQuestion: QuizQuestion? {
        currentQuestionID.flatMap { allQuestionsByID[$0] }
    }

    var isCompleted: Bool {
        totalCount > 0 && remainingIDs.isEmpty
    }

    var canSubmit: Bool {
        submissionResult == nil && !selectedAnswerIDs.isEmpty
    }

    var rulebookEdition: String {
        rulebookStore.document(for: language)?.edition ?? ""
    }

    init(
        loader: QuestionBankLoader = QuestionBankLoader(),
        store: SessionStore = SessionStore(),
        rulebookStore: RulebookStore = RulebookStore()
    ) {
        self.loader = loader
        self.store = store
        self.rulebookStore = rulebookStore
        bootstrap()
    }

    func resolvedRuleReferences(for question: QuizQuestion) -> [ResolvedRuleReference] {
        RuleReferenceResolver.resolveAll(question.ruleReferences, language: language)
    }

    func rulebookEntries(for reference: ResolvedRuleReference) -> [RulebookEntry] {
        rulebookStore.entries(for: reference, language: language)
    }

    func completedCount(for rule: RuleCategory) -> Int {
        rule.questionIDs.reduce(0) { $0 + (completedQuestionIDs.contains($1) ? 1 : 0) }
    }

    func questionCount(for ruleSelection: Set<String>) -> Int {
        ruleCategories
            .filter { ruleSelection.contains($0.ruleNumber) }
            .reduce(0) { $0 + $1.totalCount }
    }

    func updateSelectedRules(_ newSelection: Set<String>) {
        let validRuleSet = Set(ruleCategories.map(\.ruleNumber))
        let filtered = newSelection.intersection(validRuleSet)
        guard !filtered.isEmpty, filtered != selectedRuleNumbers else { return }

        selectedRuleNumbers = filtered
        recomputeActivePool()

        if let currentID = currentQuestionID, remainingIDs.contains(currentID) {
            persist()
        } else {
            advance(excluding: nil)
        }
    }

    func toggleOption(_ answerID: String) {
        guard submissionResult == nil else { return }
        if selectedAnswerIDs.contains(answerID) {
            selectedAnswerIDs.remove(answerID)
        } else {
            selectedAnswerIDs.insert(answerID)
        }
    }

    func submitAnswer() {
        guard let question = currentQuestion, canSubmit else { return }
        submissionResult = SubmissionResult(
            selectedIDs: selectedAnswerIDs,
            correctIDs: question.correctAnswerIDs
        )
    }

    func completeCurrentAndAdvance() {
        guard let currentID = currentQuestionID else { return }
        completedQuestionIDs.insert(currentID)
        remainingIDs.remove(currentID)
        advance(excluding: currentID)
    }

    func keepCurrentAndAdvance() {
        advance(excluding: currentQuestionID)
    }

    func setLanguage(_ newLanguage: AppLanguage) {
        guard newLanguage != language else { return }
        guard loadBank(for: newLanguage) else { return }
        language = newLanguage
        persist()
    }

    func resetSession() {
        completedQuestionIDs = []
        if selectedRuleNumbers.isEmpty {
            selectedRuleNumbers = Set(ruleCategories.map(\.ruleNumber))
        }
        recomputeActivePool()
        advance(excluding: nil)
    }

    private func bootstrap() {
        let saved = store.load()
        language = saved?.language ?? .zhHK

        guard loadBank(for: language) else { return }

        let allRuleSet = Set(ruleCategories.map(\.ruleNumber))

        if let saved {
            let validIDSet = Set(allQuestionIDs)
            completedQuestionIDs = Set(saved.completedQuestionIDs.filter { validIDSet.contains($0) })

            let validRules = Set(saved.selectedRuleNumbers.filter { allRuleSet.contains($0) })
            selectedRuleNumbers = validRules.isEmpty ? allRuleSet : validRules
            recomputeActivePool()

            if let savedCurrent = saved.currentQuestionID, remainingIDs.contains(savedCurrent) {
                currentQuestionID = savedCurrent
            } else {
                currentQuestionID = pickRandomQuestionID(excluding: nil)
            }
            persist()
        } else {
            selectedRuleNumbers = allRuleSet
            resetSession()
        }
    }

    @discardableResult
    private func loadBank(for targetLanguage: AppLanguage) -> Bool {
        do {
            let questions = try loader.loadQuestions(for: targetLanguage)
            allQuestionIDs = questions.map(\.id)
            allQuestionsByID = Dictionary(uniqueKeysWithValues: questions.map { ($0.id, $0) })

            var orderedRuleNumbers: [String] = []
            var namesByRule: [String: String] = [:]
            var idsByRule: [String: [String]] = [:]
            for question in questions {
                if idsByRule[question.ruleNumber] == nil {
                    orderedRuleNumbers.append(question.ruleNumber)
                    namesByRule[question.ruleNumber] = question.ruleName
                    idsByRule[question.ruleNumber] = []
                }
                idsByRule[question.ruleNumber, default: []].append(question.id)
            }
            ruleCategories = orderedRuleNumbers.map { ruleNumber in
                RuleCategory(
                    ruleNumber: ruleNumber,
                    name: namesByRule[ruleNumber] ?? ruleNumber,
                    questionIDs: idsByRule[ruleNumber] ?? []
                )
            }

            loadErrorMessage = nil
            return true
        } catch {
            loadErrorMessage = error.localizedDescription
            return false
        }
    }

    private func recomputeActivePool() {
        let activeIDs = ruleCategories
            .filter { selectedRuleNumbers.contains($0.ruleNumber) }
            .flatMap(\.questionIDs)
        totalCount = activeIDs.count
        remainingIDs = Set(activeIDs).subtracting(completedQuestionIDs)
    }

    private func advance(excluding previousID: String?) {
        selectedAnswerIDs = []
        submissionResult = nil
        currentQuestionID = pickRandomQuestionID(excluding: previousID)
        persist()
    }

    private func pickRandomQuestionID(excluding excludedID: String?) -> String? {
        guard !remainingIDs.isEmpty else { return nil }
        if remainingIDs.count == 1 {
            return remainingIDs.first
        }
        let candidates = remainingIDs.filter { $0 != excludedID }
        return candidates.randomElement() ?? remainingIDs.randomElement()
    }

    private func persist() {
        let orderedSelectedRules = ruleCategories
            .map(\.ruleNumber)
            .filter { selectedRuleNumbers.contains($0) }
        let session = SavedSession(
            completedQuestionIDs: Array(completedQuestionIDs),
            selectedRuleNumbers: orderedSelectedRules,
            currentQuestionID: currentQuestionID,
            language: language
        )
        store.save(session)
    }
}
