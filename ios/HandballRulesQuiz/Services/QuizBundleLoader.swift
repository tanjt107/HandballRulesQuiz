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

private struct PlatformRulesManifest: Decodable {
    let ready: Bool
    let sha256: String?
    let bundles: [String: String]?
}

final class QuizBundleLoader {
    static let defaultAPIBase = "https://hk-handball-data-api.hkhandball.workers.dev"
    private static let syncedShaDefaultsKey = "HandballRulesQuiz.PlatformRulesSha.v1"

    private let bundle: Bundle
    private let fileManager: FileManager
    private let defaults: UserDefaults
    private var cache: [AppLanguage: QuizDataBundle] = [:]

    init(
        bundle: Bundle = .main,
        fileManager: FileManager = .default,
        defaults: UserDefaults = .standard
    ) {
        self.bundle = bundle
        self.fileManager = fileManager
        self.defaults = defaults
    }

    func loadBundle(for language: AppLanguage) throws -> QuizDataBundle {
        if let cached = cache[language] {
            return cached
        }

        let name = language.bundleResourceName

        // Prefer previously synced bundle from hk-handball-data if valid
        if let syncedURL = cachedBundleURL(for: language),
           fileManager.fileExists(atPath: syncedURL.path),
           let data = try? Data(contentsOf: syncedURL),
           let decoded = try? JSONDecoder().decode(QuizDataBundle.self, from: data) {
            cache[language] = decoded
            return decoded
        }

        // Offline-first fallback: bundled JSON inside app resources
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

    /// Background check against hk-handball-data `/v1/rules/manifest`.
    /// Returns true if newer bundles were downloaded and validated.
    @discardableResult
    func syncFromPlatformIfNeeded(apiBase: String = QuizBundleLoader.defaultAPIBase) async -> Bool {
        let trimmedBase = apiBase.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let manifestURL = URL(string: "\(trimmedBase)/v1/rules/manifest") else { return false }

        do {
            let (manifestData, manifestResp) = try await URLSession.shared.data(from: manifestURL)
            guard (manifestResp as? HTTPURLResponse)?.statusCode == 200 else { return false }
            let manifest = try JSONDecoder().decode(PlatformRulesManifest.self, from: manifestData)
            guard manifest.ready, let remoteSha = manifest.sha256, !remoteSha.isEmpty else { return false }

            if defaults.string(forKey: Self.syncedShaDefaultsKey) == remoteSha {
                return false
            }

            let targets: [(AppLanguage, String)] = [
                (.zhHK, manifest.bundles?["zh_hk"] ?? "/v1/snapshots/rules/bundle_zh_hk.json"),
                (.en, manifest.bundles?["en"] ?? "/v1/snapshots/rules/bundle_en.json"),
            ]

            var downloaded: [(AppLanguage, Data, QuizDataBundle)] = []
            for (lang, path) in targets {
                guard let url = URL(string: "\(trimmedBase)\(path)") else { return false }
                let (data, resp) = try await URLSession.shared.data(from: url)
                guard (resp as? HTTPURLResponse)?.statusCode == 200 else { return false }
                let decoded = try JSONDecoder().decode(QuizDataBundle.self, from: data)
                downloaded.append((lang, data, decoded))
            }

            guard let dir = cacheDirectoryURL() else { return false }
            try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)

            for (lang, data, decoded) in downloaded {
                if let dest = cachedBundleURL(for: lang) {
                    try data.write(to: dest, options: .atomic)
                }
                cache[lang] = decoded
            }
            defaults.set(remoteSha, forKey: Self.syncedShaDefaultsKey)
            return true
        } catch {
            return false
        }
    }

    private func cacheDirectoryURL() -> URL? {
        fileManager
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("HandballRulesQuiz", isDirectory: true)
    }

    private func cachedBundleURL(for language: AppLanguage) -> URL? {
        cacheDirectoryURL()?.appendingPathComponent("\(language.bundleResourceName).json")
    }
}
