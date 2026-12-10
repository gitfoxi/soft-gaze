import Foundation
import Testing
@testable import SoftGazeCore

private func pick(_ scenes: [String], dropped: Set<String> = [], last: String? = nil) -> String? {
    var generator = SystemRandomNumberGenerator()
    return pickScene(from: scenes, dropped: dropped, last: last, using: &generator)
}

@Test func listsOnlyVisibleHTML() throws {
    let folder = try temporaryFolder()
    for name in ["a.html", ".b.html", "c.txt"] {
        try Data().write(to: folder.appending(path: name))
    }
    try FileManager.default.createDirectory(at: folder.appending(path: "images"), withIntermediateDirectories: false)
    #expect(listScenes(in: folder) == ["a"])
}

@Test func missingScenesFolderIsEmpty() {
    #expect(listScenes(in: URL(filePath: "/no/such/folder")) == [])
}

@Test func neverPicksDroppedOrLast() {
    for _ in 0..<200 {
        #expect(pick(["a", "b", "c"], dropped: ["a"], last: "b") == "c")
    }
}

@Test func picksEveryScene() {
    let picked = Set((0..<200).compactMap { _ in pick(["a", "b", "c"]) })
    #expect(picked == ["a", "b", "c"])
}

@Test func repeatsWhenOnlyOneLeft() {
    #expect(pick(["a", "b"], dropped: ["a"], last: "b") == "b")
}

@Test func allDroppedPicksFromAll() {
    for _ in 0..<50 {
        #expect(pick(["a", "b"], dropped: ["a", "b"], last: "a") == "b")
    }
}

@Test func noScenesGivesNil() {
    #expect(pick([]) == nil)
}
