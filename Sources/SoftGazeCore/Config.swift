import Foundation

/// The settings in config.json. Any key left out of the file gets its default.
public struct Config: Codable, Equatable, Sendable {
    public var hotkey: String
    public var chime: Bool
    public var scenesDir: String
    /// SSH machines to listen to for nudges during a sitting.
    public var watch: [String]

    public init(hotkey: String = "ctrl+opt+t", chime: Bool = false, scenesDir: String, watch: [String] = []) {
        self.hotkey = hotkey
        self.chime = chime
        self.scenesDir = scenesDir
        self.watch = watch
    }

    /// The file as written, where any key may be missing.
    private struct Partial: Decodable {
        var hotkey: String?
        var chime: Bool?
        var scenesDir: String?
        var watch: [String]?
    }

    /// Reads the file, or creates it with defaults if there is none.
    /// Throws if the file can't be understood, and leaves it alone.
    public static func load(from url: URL, defaultScenesDir: String) throws -> Config {
        var config = Config(scenesDir: defaultScenesDir)
        guard FileManager.default.fileExists(atPath: url.path) else {
            try config.save(to: url)
            return config
        }
        let partial = try JSONDecoder().decode(Partial.self, from: Data(contentsOf: url))
        if let hotkey = partial.hotkey { config.hotkey = hotkey }
        if let chime = partial.chime { config.chime = chime }
        if let scenesDir = partial.scenesDir { config.scenesDir = scenesDir }
        if let watch = partial.watch { config.watch = watch }
        return config
    }

    public func save(to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(self).write(to: url, options: .atomic)
    }
}
