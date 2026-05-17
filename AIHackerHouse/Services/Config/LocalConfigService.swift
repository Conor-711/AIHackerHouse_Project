import Foundation

struct LocalConfigService {
    enum ConfigError: LocalizedError {
        case missingConfig([String])
        case invalidConfig(String)

        var errorDescription: String? {
            switch self {
            case .missingConfig(let paths):
                return "Missing local config. Create .aihackerhouse.local.json in one of: \(paths.joined(separator: ", "))"
            case .invalidConfig(let message):
                return message
            }
        }
    }

    static let shared = LocalConfigService()

    var candidateConfigURLs: [URL] {
        let fileManager = FileManager.default
        let current = URL(fileURLWithPath: fileManager.currentDirectoryPath).appendingPathComponent(".aihackerhouse.local.json")
        let desktopProject = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Desktop")
            .appendingPathComponent("AIHackerHouse")
            .appendingPathComponent(".aihackerhouse.local.json")
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("AIHackerHouse")
            .appendingPathComponent(".aihackerhouse.local.json")
        return [current, desktopProject] + [documents].compactMap { $0 }
    }

    func loadConfig() throws -> AppConfig {
        let decoder = JSONDecoder()
        for url in candidateConfigURLs where FileManager.default.fileExists(atPath: url.path) {
            let data = try Data(contentsOf: url)
            let config = try decoder.decode(AppConfig.self, from: data)
            guard !config.dashScopeAPIKey.isEmpty, !config.dashScopeAPIKey.contains("replace-with") else {
                throw ConfigError.invalidConfig("Local config API key is empty or still uses the example value")
            }
            return config
        }
        throw ConfigError.missingConfig(candidateConfigURLs.map(\.path))
    }

    func dataDirectoryURL() throws -> URL {
        let fileManager = FileManager.default
        let projectData = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Desktop")
            .appendingPathComponent("AIHackerHouse")
            .appendingPathComponent("AIHackerHouseData")
        try fileManager.createDirectory(at: projectData, withIntermediateDirectories: true)
        return projectData
    }
}
