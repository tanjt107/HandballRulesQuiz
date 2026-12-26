import Foundation

enum QuizBundleError: LocalizedError {
    case missingBundleFile(String)
    case decodingFailed(String, Error)

    var errorDescription: String? {
        switch self {
        case .missingBundleFile(let name):
            return "Missing compiled bundle: \(name).json"
        case .decodingFailed(let name, let err):
            return "Failed to decode \(name).json: \(err.localizedDescription)"
        }
    }
}

final class QuizBundleLoader {
    private let bundle: Bundle
    private var cache: [AppLanguage: QuizDataBundle] = [:]

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    func loadBundle(for language: AppLanguage) throws -> QuizDataBundle {
        if let cached = cache[language] {
            return cached
        }

        let name = language.bundleResourceName
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            throw QuizBundleError.missingBundleFile(name)
        }

        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode(QuizDataBundle.self, from: data)
            cache[language] = decoded
            return decoded
        } catch {
            throw QuizBundleError.decodingFailed(name, error)
        }
    }
}
