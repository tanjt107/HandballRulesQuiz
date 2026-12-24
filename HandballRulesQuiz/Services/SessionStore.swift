import Foundation

struct SavedSession: Codable, Equatable {
    var completedQuestionIDs: [String]
    var selectedRuleNumbers: [String]
    var currentQuestionID: String?
    var language: AppLanguage
}

final class SessionStore {
    private let defaults: UserDefaults
    private let storageKey: String

    init(defaults: UserDefaults = .standard, storageKey: String = "HandballRulesQuiz.SavedSession.v1") {
        self.defaults = defaults
        self.storageKey = storageKey
    }

    func load() -> SavedSession? {
        guard let data = defaults.data(forKey: storageKey) else {
            return nil
        }
        return try? JSONDecoder().decode(SavedSession.self, from: data)
    }

    func save(_ session: SavedSession) {
        if let data = try? JSONEncoder().encode(session) {
            defaults.set(data, forKey: storageKey)
        }
    }
}
