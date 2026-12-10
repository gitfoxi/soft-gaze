import Foundation

/// Listens to one machine over ssh for the length of a sitting. Both callbacks arrive on the main thread.
@MainActor public final class RemoteWatcher {
    private let host: String
    private let program: URL
    private let onNudge: () -> Void
    private let onFailure: (String) -> Void
    private let process = Process()
    private var stopped = false
    private var partialLine = Data()

    /// `program` is only ever something other than ssh in tests.
    public init(
        host: String, program: URL = URL(filePath: "/usr/bin/ssh"),
        onNudge: @escaping () -> Void, onFailure: @escaping (String) -> Void
    ) {
        self.host = host
        self.program = program
        self.onNudge = onNudge
        self.onFailure = onFailure
    }

    public func start() {
        guard let arguments = sshArguments(host: host) else {
            onFailure(host)
            return
        }
        let output = Pipe()
        process.executableURL = program
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.standardOutput = output
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil }  // ssh has ended
            DispatchQueue.main.async { self?.received(data) }
        }
        process.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async { self?.exited() }
        }
        do { try process.run() } catch { onFailure(host) }
    }

    public func stop() {
        stopped = true
        if process.isRunning { process.terminate() }
    }

    private func received(_ data: Data) {
        guard !stopped else { return }
        partialLine += data
        while let newline = partialLine.firstIndex(of: UInt8(ascii: "\n")) {
            let line = String(decoding: partialLine[..<newline], as: UTF8.self)
            partialLine = Data(partialLine[partialLine.index(after: newline)...])
            if isRemoteNudge(line) { onNudge() }
        }
    }

    private func exited() {
        if !stopped { onFailure(host) }
    }
}
