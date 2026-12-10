import Carbon.HIToolbox
import Foundation
import Testing
@testable import SoftGazeCore

/// A new empty folder for one test.
func temporaryFolder() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appending(path: "softgaze-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@Test func missingFileWritesDefaults() throws {
    let file = try temporaryFolder().appending(path: "new/config.json")
    let config = try Config.load(from: file, defaultScenesDir: "/scenes")
    #expect(config == Config(hotkey: "ctrl+opt+t", chime: false, scenesDir: "/scenes", watch: []))
    #expect(FileManager.default.fileExists(atPath: file.path))
    #expect(try Config.load(from: file, defaultScenesDir: "/other") == config)
}

@Test func missingKeysUseDefaults() throws {
    let file = try temporaryFolder().appending(path: "config.json")
    try Data(#"{"chime": true}"#.utf8).write(to: file)
    let config = try Config.load(from: file, defaultScenesDir: "/scenes")
    #expect(config == Config(hotkey: "ctrl+opt+t", chime: true, scenesDir: "/scenes", watch: []))
}

@Test func badJSONThrowsAndIsNotOverwritten() throws {
    let file = try temporaryFolder().appending(path: "config.json")
    try Data("{oops".utf8).write(to: file)
    #expect(throws: (any Error).self) { try Config.load(from: file, defaultScenesDir: "/scenes") }
    #expect(try String(contentsOf: file, encoding: .utf8) == "{oops")
}

@Test func parsesDefaultHotkey() {
    let hotkey = Hotkey("ctrl+opt+t")
    #expect(hotkey?.keyCode == 17)
    #expect(hotkey?.modifiers == UInt32(controlKey | optionKey))
}

@Test(arguments: ["", "t", "ctrl+", "ctrl+nope"]) func rejectsBadHotkeys(_ text: String) {
    #expect(Hotkey(text) == nil)
}
