import Foundation

/// What you thought of a scene when you left it.
public enum Verdict: String, Sendable {
    case keep, drop, none
}

/// verdicts.tsv: one line per sitting, "date, scene, verdict, seconds".
/// It is meant to be edited by hand, so lines that make no sense are skipped.
public struct VerdictLog {
    private let url: URL

    private struct Entry {
        let scene: String
        let verdict: Verdict
    }

    public init(url: URL) {
        self.url = url
    }

    public func append(scene: String, verdict: Verdict, seconds: Int, date: Date) throws {
        // Throws rather than replacing a file it can't read.
        var text = FileManager.default.fileExists(atPath: url.path)
            ? try String(contentsOf: url, encoding: .utf8) : ""
        if !text.isEmpty && !text.hasSuffix("\n") { text += "\n" }
        text += "\(date.ISO8601Format())\t\(scene)\t\(verdict.rawValue)\t\(seconds)\n"
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url, options: .atomic)
    }

    /// Scenes whose latest keep or drop was a drop.
    public func dropped() -> Set<String> {
        var dropped: Set<String> = []
        for entry in read().entries {
            switch entry.verdict {
            case .drop: dropped.insert(entry.scene)
            case .keep: dropped.remove(entry.scene)
            case .none: break
            }
        }
        return dropped
    }

    public func lastScene() -> String? {
        read().entries.last?.scene
    }

    public func badLineCount() -> Int {
        read().badLines
    }

    /// The file is there but isn't readable text, so its drops can't be honored.
    public func isUnreadable() -> Bool {
        FileManager.default.fileExists(atPath: url.path) && (try? String(contentsOf: url, encoding: .utf8)) == nil
    }

    private func read() -> (entries: [Entry], badLines: Int) {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return ([], 0) }
        var entries: [Entry] = []
        var badLines = 0
        for line in text.split(whereSeparator: \.isNewline) {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            if fields.count == 4, !fields[1].isEmpty, let verdict = Verdict(rawValue: fields[2]) {
                entries.append(Entry(scene: fields[1], verdict: verdict))
            } else {
                badLines += 1
            }
        }
        return (entries, badLines)
    }
}
