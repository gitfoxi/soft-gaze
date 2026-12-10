import Foundation
import Testing
@testable import SoftGazeCore

private func setTime(_ seconds: TimeInterval, on file: URL) throws {
    let date = Date(timeIntervalSince1970: seconds)
    try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path)
}

@Test func oldNudgeIsIgnored() throws {
    let file = try temporaryFolder().appending(path: "nudge")
    try Data().write(to: file)
    var nudge = NudgeFile(url: file)
    #expect(nudge.check() == false)
}

@Test func touchNudgesOnce() throws {
    let file = try temporaryFolder().appending(path: "nudge")
    try Data().write(to: file)
    try setTime(1000, on: file)
    var nudge = NudgeFile(url: file)
    try setTime(1001, on: file)
    #expect(nudge.check() == true)
    #expect(nudge.check() == false)
}

@Test func fileCreatedLaterNudges() throws {
    let file = try temporaryFolder().appending(path: "nudge")
    var nudge = NudgeFile(url: file)
    #expect(nudge.check() == false)
    try Data().write(to: file)
    #expect(nudge.check() == true)
}

@Test func onlyExactLineCounts() {
    #expect(isRemoteNudge("nudge"))
    #expect(!isRemoteNudge("Welcome!"))
    #expect(!isRemoteNudge(""))
    #expect(!isRemoteNudge("nudge me"))
}

@Test func sshArgumentsAreExact() {
    #expect(sshArguments(host: "pad") == [
        "-o", "BatchMode=yes", "-o", "ConnectTimeout=5", "-o", "ServerAliveInterval=15", "--", "pad",
        "touch ~/.soft-gaze-nudge; exec tail -n 0 -F ~/.soft-gaze-nudge",
    ])
}

@Test(arguments: ["-oProxyCommand=x", "", "a b"]) func rejectsOddHosts(_ host: String) {
    #expect(sshArguments(host: host) == nil)
}
