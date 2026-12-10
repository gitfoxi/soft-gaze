import Foundation

/// The windows cover everything, Force Quit included, so a frozen app would trap you.
/// While running, this ends the whole app if the main thread stops answering for about 5 seconds.
/// It counts missed answers rather than time, so the Mac going to sleep doesn't set it off.
final class Watchdog: @unchecked Sendable {
    private let lock = NSLock()
    private var running = true
    private var missed = 0

    init() {
        let thread = Thread { [self] in
            while true {
                Thread.sleep(forTimeInterval: 1)
                lock.lock()
                let (stillRunning, misses) = (running, missed)
                missed += 1
                lock.unlock()
                if !stillRunning { return }
                if misses >= 5 { _exit(1) }
                DispatchQueue.main.async { [self] in
                    lock.withLock { missed = 0 }
                }
            }
        }
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    func stop() {
        lock.withLock { running = false }
    }
}
