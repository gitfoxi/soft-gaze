import Foundation
import Testing
@testable import SoftGazeCore

private func newLog() throws -> (log: VerdictLog, file: URL) {
    let file = try temporaryFolder().appending(path: "verdicts.tsv")
    return (VerdictLog(url: file), file)
}

private func add(_ verdict: Verdict, _ scene: String, to log: VerdictLog) throws {
    try log.append(scene: scene, verdict: verdict, seconds: 60, date: Date(timeIntervalSince1970: 0))
}

@Test func missingLogIsEmpty() throws {
    let (log, _) = try newLog()
    #expect(log.dropped().isEmpty)
    #expect(log.lastScene() == nil)
    #expect(log.badLineCount() == 0)
}

@Test func lineFormat() throws {
    let (log, file) = try newLog()
    try log.append(scene: "leaves", verdict: .keep, seconds: 95, date: Date(timeIntervalSince1970: 0))
    #expect(try String(contentsOf: file, encoding: .utf8) == "1970-01-01T00:00:00Z\tleaves\tkeep\t95\n")
}

@Test func latestVerdictWins() throws {
    let (log, _) = try newLog()
    try add(.drop, "leaves", to: log)
    try add(.keep, "leaves", to: log)
    #expect(log.dropped().isEmpty)
    try add(.drop, "leaves", to: log)
    #expect(log.dropped() == ["leaves"])
}

@Test func noneDoesNotUndoDrop() throws {
    let (log, _) = try newLog()
    try add(.drop, "leaves", to: log)
    try add(.none, "leaves", to: log)
    #expect(log.dropped() == ["leaves"])
}

@Test func deletingLineUndoesDrop() throws {
    let (log, file) = try newLog()
    try add(.keep, "water", to: log)
    try add(.drop, "leaves", to: log)
    let kept = try String(contentsOf: file, encoding: .utf8).split(separator: "\n")[0]
    try Data("\(kept)\n".utf8).write(to: file)
    #expect(log.dropped().isEmpty)
    #expect(log.lastScene() == "water")
}

@Test func badLinesAreSkippedAndCounted() throws {
    let (log, file) = try newLog()
    let text = "2026-12-10T10:00:00Z\tleaves\tdrop\t5\ngarbage\n2026-12-10T10:01:00Z\twater\tdrop\t5\n"
    try Data(text.utf8).write(to: file)
    #expect(log.dropped() == ["leaves", "water"])
    #expect(log.badLineCount() == 1)
}

@Test func appendAfterMissingNewline() throws {
    let (log, file) = try newLog()
    try Data("2026-12-10T10:00:00Z\tleaves\tdrop\t5".utf8).write(to: file)
    try add(.drop, "water", to: log)
    #expect(log.dropped() == ["leaves", "water"])
    #expect(log.badLineCount() == 0)
}

@Test func otherEncodingIsReportedAndNotOverwritten() throws {
    let (log, file) = try newLog()
    #expect(log.isUnreadable() == false)
    let original = "2026-12-10T10:00:00Z\tleaves\tdrop\t5\n".data(using: .utf16)!
    try original.write(to: file)
    #expect(log.isUnreadable() == true)
    #expect(throws: (any Error).self) { try add(.drop, "water", to: log) }
    #expect(try Data(contentsOf: file) == original)
}
