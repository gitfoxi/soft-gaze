import Foundation
import Testing
@testable import SoftGazeCore

/// A stand-in for ssh: a shell script that ignores its arguments.
private func fakeSSH(_ script: String) throws -> URL {
    let file = try temporaryFolder().appending(path: "ssh")
    try Data("#!/bin/sh\n\(script)\n".utf8).write(to: file)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
    return file
}

@MainActor private final class Heard {
    var nudges = 0
    var failures: [String] = []

    func watcher(host: String = "pad", _ script: String) throws -> RemoteWatcher {
        RemoteWatcher(
            host: host, program: try fakeSSH(script),
            onNudge: { self.nudges += 1 }, onFailure: { self.failures.append($0) })
    }

    /// Waits until something is true, for at most 5 seconds.
    func wait(until done: () -> Bool) async throws {
        for _ in 0..<100 where !done() { try await Task.sleep(for: .milliseconds(50)) }
    }
}

@MainActor @Test func greetingIsIgnoredAndNudgeIsHeard() async throws {
    let heard = Heard()
    let watcher = try heard.watcher("echo Welcome; printf 'nu'; sleep 0.2; echo dge; exec sleep 30")
    watcher.start()
    try await heard.wait { heard.nudges > 0 }
    #expect(heard.nudges == 1)
    #expect(heard.failures == [])
    watcher.stop()
}

@MainActor @Test func exitIsAFailure() async throws {
    let heard = Heard()
    let watcher = try heard.watcher("exit 255")
    watcher.start()
    try await heard.wait { !heard.failures.isEmpty }
    #expect(heard.failures == ["pad"])
}

@MainActor @Test func stoppingIsNotAFailure() async throws {
    let heard = Heard()
    let watcher = try heard.watcher("exec sleep 30")
    watcher.start()
    watcher.stop()
    try await Task.sleep(for: .milliseconds(500))
    #expect(heard.failures == [])
}

@MainActor @Test func oddHostIsAFailure() throws {
    let heard = Heard()
    try heard.watcher(host: "-oProxyCommand=x", "echo nudge").start()
    #expect(heard.failures == ["-oProxyCommand=x"])
}
