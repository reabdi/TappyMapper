import Foundation

/// Loads and saves the mapping config as JSON. A missing or unreadable file never crashes the app:
/// it falls back to an empty config, and an unreadable file is kept as `<name>.bak`.
public final class ConfigStore: @unchecked Sendable {
    public let fileURL: URL

    public init(fileURL: URL = ConfigStore.defaultURL) {
        self.fileURL = fileURL
    }

    public static var defaultURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("TappyMapper/config.json")
    }

    public func load() -> Config {
        guard let data = try? Data(contentsOf: fileURL) else { return .empty }
        do {
            return try JSONDecoder().decode(Config.self, from: data)
        } catch {
            let backup = fileURL.appendingPathExtension("bak")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.copyItem(at: fileURL, to: backup)
            return .empty
        }
    }

    public func save(_ config: Config) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(config).write(to: fileURL, options: .atomic)
    }
}
