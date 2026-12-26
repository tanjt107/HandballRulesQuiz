import XCTest
@testable import HandballRulesQuiz

@MainActor
final class HandballRulesQuizTests: XCTestCase {
    private var testSuiteName: String!
    private var testDefaults: UserDefaults!

    override func setUp() {
        super.setUp()
        testSuiteName = "HandballRulesQuizTests.\(UUID().uuidString)"
        testDefaults = UserDefaults(suiteName: testSuiteName)!
    }

    override func tearDown() {
        testDefaults.removePersistentDomain(forName: testSuiteName)
        testDefaults = nil
        super.tearDown()
    }

    func testLoadsAll432QuestionsForBothLanguagesWithMatchingKeys() throws {
        let loader = QuizBundleLoader(bundle: .main)
        let zhBundle = try loader.loadBundle(for: .zhHK)
        let enBundle = try loader.loadBundle(for: .en)

        XCTAssertEqual(zhBundle.questions.count, 432)
        XCTAssertEqual(enBundle.questions.count, 432)

        for (zh, en) in zip(zhBundle.questions, enBundle.questions) {
            XCTAssertEqual(zh.id, en.id)
            XCTAssertEqual(zh.correctAnswerIDs, en.correctAnswerIDs, "Answer mismatch on \(zh.id)")
            XCTAssertFalse(zh.ruleReferences.isEmpty, "Missing RuleReferences on \(zh.id)")
            XCTAssertFalse(zh.correctAnswerIDs.isEmpty, "No correct answer on \(zh.id)")
        }

        let q850Zh = try XCTUnwrap(zhBundle.questions.first { $0.id == "8.50" })
        let q850En = try XCTUnwrap(enBundle.questions.first { $0.id == "8.50" })
        XCTAssertEqual(q850Zh.correctAnswerIDs, Set(["b", "c", "e"]))
        XCTAssertEqual(q850En.correctAnswerIDs, Set(["b", "c", "e"]))
    }

    func testPreResolvedRuleReferenceLocalizationForZhHK() throws {
        let loader = QuizBundleLoader(bundle: .main)
        let zhBundle = try loader.loadBundle(for: .zhHK)
        let enBundle = try loader.loadBundle(for: .en)

        let sarZh = try XCTUnwrap(zhBundle.questions.first { $0.id == "SAR1" })
        let sarEn = try XCTUnwrap(enBundle.questions.first { $0.id == "SAR1" })
        XCTAssertTrue(sarZh.ruleReferences.contains { $0.displayLabel.contains("替補區規則") })
        XCTAssertTrue(sarEn.ruleReferences.contains { $0.displayLabel.contains("Substitution Area Regulations") })

        let allZhLabels = zhBundle.questions.flatMap(\.ruleReferences).map(\.displayLabel)
        XCTAssertTrue(allZhLabels.contains { $0.contains("規則註釋") })
        XCTAssertTrue(allZhLabels.contains { $0.contains("電子隊暫停規則") })
    }

    func testCorrectAnswerCompleteVsKeepAndPersistence() throws {
        let store = SessionStore(defaults: testDefaults, storageKey: "test.session")
        let vm = QuizViewModel(loader: QuizBundleLoader(bundle: .main), store: store)

        XCTAssertNil(vm.loadErrorMessage)
        XCTAssertEqual(vm.totalCount, 432)
        XCTAssertEqual(vm.remainingCount, 432)

        // 1. Answer first question correctly -> choose Keep in Pool
        let firstQ = try XCTUnwrap(vm.currentQuestion)
        for id in firstQ.correctAnswerIDs {
            vm.toggleOption(id)
        }
        vm.submitAnswer()
        XCTAssertEqual(vm.submissionResult?.isFullyCorrect, true)

        vm.keepCurrentAndAdvance()
        XCTAssertEqual(vm.remainingCount, 432)
        XCTAssertNotEqual(vm.currentQuestionID, firstQ.id, "Should not repeat immediately when >1 question remains")

        // 2. Answer next question correctly -> choose Complete & Next
        let secondQ = try XCTUnwrap(vm.currentQuestion)
        for id in secondQ.correctAnswerIDs {
            vm.toggleOption(id)
        }
        vm.submitAnswer()
        XCTAssertEqual(vm.submissionResult?.isFullyCorrect, true)

        vm.completeCurrentAndAdvance()
        XCTAssertEqual(vm.remainingCount, 431)
        XCTAssertEqual(vm.completedCount, 1)
        XCTAssertFalse(vm.remainingIDs.contains(secondQ.id))

        // 3. Switch language -> progress and current question ID preserved
        let activeIDBeforeSwitch = vm.currentQuestionID
        vm.setLanguage(.en)
        XCTAssertEqual(vm.language, .en)
        XCTAssertEqual(vm.remainingCount, 431)
        XCTAssertEqual(vm.currentQuestionID, activeIDBeforeSwitch)

        // 4. Re-initialize ViewModel from same SessionStore -> restores exact saved session
        let restoredVM = QuizViewModel(loader: QuizBundleLoader(bundle: .main), store: store)
        XCTAssertEqual(restoredVM.language, .en)
        XCTAssertEqual(restoredVM.remainingCount, 431)
        XCTAssertEqual(restoredVM.currentQuestionID, activeIDBeforeSwitch)

        // 5. Reset session restores all 432 questions
        restoredVM.resetSession()
        XCTAssertEqual(restoredVM.remainingCount, 432)
        XCTAssertEqual(restoredVM.completedCount, 0)
        XCTAssertNotNil(restoredVM.currentQuestion)
    }

    func testIncorrectAnswerStaysInPoolAndMarksMissedAndWrong() throws {
        let store = SessionStore(defaults: testDefaults, storageKey: "test.wrong")
        let vm = QuizViewModel(loader: QuizBundleLoader(bundle: .main), store: store)

        let q = try XCTUnwrap(vm.currentQuestion)
        let wrongOption = try XCTUnwrap(q.answers.first { !$0.isCorrect })
        vm.toggleOption(wrongOption.answerNumber)
        vm.submitAnswer()

        let result = try XCTUnwrap(vm.submissionResult)
        XCTAssertFalse(result.isFullyCorrect)
        XCTAssertEqual(result.state(for: wrongOption), .wrongSelected)
        if let correctOption = q.answers.first(where: \.isCorrect) {
            XCTAssertEqual(result.state(for: correctOption), .missedCorrect)
        }

        vm.keepCurrentAndAdvance()
        XCTAssertEqual(vm.remainingCount, 432)
        XCTAssertTrue(vm.remainingIDs.contains(q.id))
    }

    func testRuleSelectionFilteringPreservesProgressAndGlobalReset() throws {
        let store = SessionStore(defaults: testDefaults, storageKey: "test.rules")
        let vm = QuizViewModel(loader: QuizBundleLoader(bundle: .main), store: store)

        XCTAssertEqual(vm.ruleCategories.count, 19)
        XCTAssertEqual(vm.selectedRuleNumbers.count, 19)

        // Select Rules 1 (4 Qs), 3 (4 Qs), 5 (13 Qs) = 21 Qs
        vm.updateSelectedRules(Set(["1", "3", "5"]))
        XCTAssertEqual(vm.selectedRuleNumbers, Set(["1", "3", "5"]))
        XCTAssertEqual(vm.totalCount, 21)
        XCTAssertEqual(vm.remainingCount, 21)
        let currentQ = try XCTUnwrap(vm.currentQuestion)
        XCTAssertTrue(["1", "3", "5"].contains(currentQ.ruleNumber))

        // Attempting empty selection is ignored
        vm.updateSelectedRules([])
        XCTAssertEqual(vm.selectedRuleNumbers, Set(["1", "3", "5"]))

        // Complete the current question
        for id in currentQ.correctAnswerIDs {
            vm.toggleOption(id)
        }
        vm.submitAnswer()
        vm.completeCurrentAndAdvance()
        XCTAssertEqual(vm.completedCount, 1)
        XCTAssertEqual(vm.remainingCount, 20)
        XCTAssertEqual(vm.globalCompletedCount, 1)

        // Switch to Rule 2 only (56 Qs) -> progress bar reflects Rule 2 (0/56), global completion preserved
        vm.updateSelectedRules(Set(["2"]))
        XCTAssertEqual(vm.totalCount, 56)
        XCTAssertEqual(vm.completedCount, 0)
        XCTAssertEqual(vm.remainingCount, 56)
        XCTAssertEqual(vm.globalCompletedCount, 1)
        XCTAssertEqual(vm.currentQuestion?.ruleNumber, "2")

        // Switch back to Rules 1, 3, 5 -> previous completion is still preserved
        vm.updateSelectedRules(Set(["1", "3", "5"]))
        XCTAssertEqual(vm.totalCount, 21)
        XCTAssertEqual(vm.completedCount, 1)
        XCTAssertEqual(vm.remainingCount, 20)

        // Reload from store -> preserves selected rules and completed progress
        let reloaded = QuizViewModel(loader: QuizBundleLoader(bundle: .main), store: store)
        XCTAssertEqual(reloaded.selectedRuleNumbers, Set(["1", "3", "5"]))
        XCTAssertEqual(reloaded.totalCount, 21)
        XCTAssertEqual(reloaded.completedCount, 1)
        XCTAssertEqual(reloaded.remainingCount, 20)

        // Reset clears all 432 globally while keeping the current rule selection
        reloaded.resetSession()
        XCTAssertEqual(reloaded.selectedRuleNumbers, Set(["1", "3", "5"]))
        XCTAssertEqual(reloaded.globalCompletedCount, 0)
        XCTAssertEqual(reloaded.completedCount, 0)
        XCTAssertEqual(reloaded.remainingCount, 21)
    }

    func testAll432QuestionsRuleReferencesResolveInBothLanguages() throws {
        let loader = QuizBundleLoader(bundle: .main)
        let enBundle = try loader.loadBundle(for: .en)
        let zhBundle = try loader.loadBundle(for: .zhHK)

        XCTAssertEqual(Set(enBundle.rulebook.keys), Set(zhBundle.rulebook.keys))
        XCTAssertGreaterThanOrEqual(enBundle.rulebook.count, 200)

        for bundle in [enBundle, zhBundle] {
            XCTAssertEqual(bundle.questions.count, 432)
            for question in bundle.questions {
                XCTAssertFalse(question.ruleReferences.isEmpty, "No resolved chips for Q \(question.id) (\(bundle.language))")
                for chip in question.ruleReferences {
                    XCTAssertFalse(chip.entryIDs.isEmpty, "Unresolved ref '\(chip.rawReference)' on Q \(question.id)")
                    for id in chip.entryIDs {
                        let entry = try XCTUnwrap(bundle.rulebook[id], "Missing rulebook entry \(id) on Q \(question.id)")
                        XCTAssertFalse(entry.paragraphs.isEmpty, "Empty rulebook entry \(id)")
                    }
                }
            }
        }

        let q871 = try XCTUnwrap(enBundle.questions.first { $0.id == "8.71" })
        let q871Guideline = try XCTUnwrap(q871.ruleReferences.last)
        XCTAssertEqual(q871Guideline.entryIDs.first, "guideline:8:11b:advantage")
        XCTAssertFalse(q871Guideline.entryIDs.contains("guideline:8:5"))

        let hasHighlights = enBundle.questions
            .flatMap(\.ruleReferences)
            .contains { !($0.highlights ?? [:]).isEmpty }
        XCTAssertTrue(hasHighlights)
    }
}
