import Foundation

/// A nudge on this Mac: something ran `touch` on the nudge file.
/// Only touches after this value is made count.
public struct NudgeFile {
    private let url: URL
    private var lastSeen: Date?

    public init(url: URL) {
        self.url = url
        lastSeen = Self.modified(url)
    }

    /// True once for each newer time on the file.
    public mutating func check() -> Bool {
        guard let modified = Self.modified(url) else { return false }
        if let lastSeen, modified <= lastSeen { return false }
        lastSeen = modified
        return true
    }

    private static func modified(_ url: URL) -> Date? {
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        return attributes?[.modificationDate] as? Date
    }
}

/// Other output, such as a greeting from the machine's shell, isn't a nudge.
public func isRemoteNudge(_ line: String) -> Bool {
    line == "nudge"
}

/// Arguments for an ssh that prints each new line of the machine's nudge file.
/// Nil if the name could be read as an ssh option or isn't a single word.
public func sshArguments(host: String) -> [String]? {
    guard !host.isEmpty, !host.hasPrefix("-"), !host.contains(where: \.isWhitespace) else { return nil }
    return [
        "-o", "BatchMode=yes", "-o", "ConnectTimeout=5", "-o", "ServerAliveInterval=15", "--", host,
        "touch ~/.soft-gaze-nudge; exec tail -n 0 -F ~/.soft-gaze-nudge",
    ]
}
