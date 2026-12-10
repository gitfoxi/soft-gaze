import Foundation

/// Names of the scenes in a folder: its visible .html files, without the extension.
public func listScenes(in folder: URL) -> [String] {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
    return names
        .filter { $0.hasSuffix(".html") && !$0.hasPrefix(".") }
        .map { String($0.dropLast(".html".count)) }
        .sorted()
}

/// A random scene that isn't dropped and isn't the last one shown.
/// If every scene is dropped, all of them count again. The last one repeats only if there is no other.
public func pickScene<R: RandomNumberGenerator>(
    from scenes: [String], dropped: Set<String>, last: String?, using generator: inout R
) -> String? {
    let liked = scenes.filter { !dropped.contains($0) }
    let pool = liked.isEmpty ? scenes : liked
    let fresh = pool.filter { $0 != last }
    return (fresh.isEmpty ? pool : fresh).randomElement(using: &generator)
}
