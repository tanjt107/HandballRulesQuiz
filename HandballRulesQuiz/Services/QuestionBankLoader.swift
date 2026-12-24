import Foundation

enum QuestionBankError: LocalizedError {
    case missingRuleFile(String)
    case decodingFailed(String, Error)

    var errorDescription: String? {
        switch self {
        case .missingRuleFile(let name):
            return "Missing bundled rule file: \(name)"
        case .decodingFailed(let name, let err):
            return "Failed to decode \(name): \(err.localizedDescription)"
        }
    }
}

final class QuestionBankLoader {
    static let ruleFileNames: [String] = [
        "Rule01", "Rule02", "Rule03", "Rule04", "Rule05", "Rule06",
        "Rule07", "Rule08", "Rule09", "Rule10", "Rule11", "Rule12",
        "Rule13", "Rule14", "Rule15", "Rule16", "Rule17", "Rule18",
        "RuleSAR",
    ]

    private let bundle: Bundle
    private var cache: [AppLanguage: [QuizQuestion]] = [:]

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    func loadQuestions(for language: AppLanguage) throws -> [QuizQuestion] {
        if let cached = cache[language] {
            return cached
        }

        let decoder = JSONDecoder()
        var questions: [QuizQuestion] = []
        let subdirectory = "Rules/\(language.folderName)"

        for fileName in Self.ruleFileNames {
            guard let url = resolveURL(fileName: fileName, subdirectory: subdirectory) else {
                throw QuestionBankError.missingRuleFile("\(subdirectory)/\(fileName).json")
            }

            do {
                let data = try Data(contentsOf: url)
                let ruleFile = try decoder.decode(RuleFile.self, from: data)
                let mapped = ruleFile.questions.map { raw in
                    QuizQuestion(
                        id: raw.questionNumber,
                        ruleNumber: ruleFile.ruleNumber,
                        ruleName: ruleFile.name,
                        phrase: raw.phrase,
                        answers: raw.answers,
                        ruleReferences: raw.ruleReferences
                    )
                }
                questions.append(contentsOf: mapped)
            } catch {
                throw QuestionBankError.decodingFailed("\(subdirectory)/\(fileName).json", error)
            }
        }

        cache[language] = questions
        return questions
    }

    private func resolveURL(fileName: String, subdirectory: String) -> URL? {
        if let url = bundle.url(forResource: fileName, withExtension: "json", subdirectory: subdirectory) {
            return url
        }
        if let resourceURL = bundle.resourceURL {
            let direct = resourceURL.appendingPathComponent(subdirectory).appendingPathComponent("\(fileName).json")
            if FileManager.default.fileExists(atPath: direct.path) {
                return direct
            }
        }
        return nil
    }
}
