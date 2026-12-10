import AppKit
import SoftGazeCore

/// One sitting, from fade-in to fade-out.
@MainActor final class Sitting {
    /// Set if the sitting closed itself because it couldn't hold the keyboard.
    private(set) var lostKeyboard = false

    private let scene: String
    private let scenesDir: URL
    private let onEnd: (Verdict, Int) -> Void
    private let seed = UInt32.random(in: 1...UInt32.max)
    private let previousApp: NSRunningApplication?
    private var windows: [CGDirectDisplayID: SittingWindow] = [:]
    private var hasCoveredScreens = false
    private var leavingKey: Int?
    private var monitor: Any?
    private var observers: [any NSObjectProtocol] = []
    private var activity: (any NSObjectProtocol)?
    private var watchdog: Watchdog?
    private var started = ContinuousClock.now
    private var warmed = false
    private var ended = false

    init(
        scene: String, config: Config, returnTo previousApp: NSRunningApplication?,
        onEnd: @escaping (Verdict, Int) -> Void
    ) {
        self.scene = scene
        self.previousApp = previousApp
        scenesDir = URL(filePath: config.scenesDir)
        self.onEnd = onEnd
    }

    func start() {
        started = .now
        watchdog = Watchdog()
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Soft Gaze sitting")
        NSApp.unhideWithoutActivation()
        matchWindowsToScreens()

        let events: NSEvent.EventTypeMask = [
            .keyDown, .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp,
            .otherMouseDown, .otherMouseUp, .scrollWheel, .magnify, .swipe, .smartMagnify,
        ]
        monitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            if event.type == .keyDown { self?.pressed(event) }
            return nil
        }
        observe(NSWindow.didResignKeyNotification) { $0.holdKeyboard() }
        observe(NSApplication.didResignActiveNotification) { $0.holdKeyboard() }
        // Hiding the cursor only works for the app in front, so hide it again on getting there.
        observe(NSApplication.didBecomeActiveNotification) { sitting in
            guard !sitting.ended else { return }
            NSCursor.unhide()
            NSCursor.hide()
        }
        observe(NSApplication.didChangeScreenParametersNotification) { $0.matchWindowsToScreens() }

        NSApp.presentationOptions = [.hideDock, .hideMenuBar, .disableProcessSwitching, .disableHideApplication]
        NSCursor.hide()
        holdKeyboard()
    }

    /// The nudge: warms the scene. Never ends the sitting. False if it was already warm or is ending.
    func warm() -> Bool {
        guard !warmed, !ended else { return false }
        warmed = true
        windows.values.forEach { $0.warm(seconds: 8) }
        return true
    }

    func end(_ verdict: Verdict) {
        finish(verdict, fadeSeconds: 0.6)
    }

    private var hasKeyboard: Bool { windows.values.contains { $0.isKeyWindow } }

    /// For the test run only.
    var status: String {
        "displays \(windows.count), keyboard \(hasKeyboard), in front \(NSApp.isActive), warm \(warmed), scene \(scene)"
    }

    private func pressed(_ event: NSEvent) {
        guard !ended else { return }
        let modified = !event.modifierFlags.isDisjoint(with: [.command, .control, .option])
        if let verdict = verdict(forKeyCode: Int(event.keyCode), withModifiers: modified) {
            leavingKey = Int(event.keyCode)
            end(verdict)
        }
    }

    /// Takes the keyboard. If that fails for a second, the sitting closes,
    /// so that keys can't reach an app hidden behind it.
    private func holdKeyboard() {
        guard !ended else { return }
        NSApp.activate()
        if !hasKeyboard { windows.values.first?.makeKeyAndOrderFront(nil) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self, !ended, !hasKeyboard else { return }
            lostKeyboard = true
            finish(.none, fadeSeconds: 0)
        }
    }

    /// One window on every current display, including any plugged in during the sitting.
    private func matchWindowsToScreens() {
        // While displays are being swapped there can be none for a moment. Another notice follows.
        guard !ended, !NSScreen.screens.isEmpty else { return }
        let pointer = NSEvent.mouseLocation
        var matched: [CGDirectDisplayID: SittingWindow] = [:]
        for screen in NSScreen.screens {
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
            else { continue }
            if let window = windows[id] {
                window.fit(screen)
                matched[id] = window
                continue
            }
            let window = SittingWindow(
                screen: screen, scene: scene, scenesDir: scenesDir, seed: seed,
                isMain: !hasCoveredScreens && NSMouseInRect(pointer, screen.frame, false))
            window.fadeIn()
            if warmed { window.warm(seconds: 2) }
            matched[id] = window
        }
        // Forget the old windows before hiding them, so the keyboard can't go back to one of them.
        let removed = windows.filter { matched[$0.key] == nil }.values
        windows = matched
        if hasCoveredScreens { holdKeyboard() }
        hasCoveredScreens = true
        removed.forEach { $0.orderOut(nil) }
    }

    private func finish(_ verdict: Verdict, fadeSeconds: Double) {
        guard !ended else { return }
        ended = true
        let seconds = Int((ContinuousClock.now - started).components.seconds)
        windows.values.forEach { fade($0, to: 0, seconds: fadeSeconds) }
        DispatchQueue.main.asyncAfter(deadline: .now() + fadeSeconds) { [self] in
            afterKeyIsUp(tries: 40) { [self] in close(verdict, seconds) }
        }
    }

    /// A key still held down would go on repeating in the next app, and Esc there interrupts Claude.
    /// So the keyboard is kept until the key is up, for 2 seconds at most.
    private func afterKeyIsUp(tries: Int, _ action: @escaping @MainActor () -> Void) {
        guard tries > 0, let leavingKey,
            CGEventSource.keyState(.combinedSessionState, key: CGKeyCode(leavingKey))
        else { return action() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [self] in
            afterKeyIsUp(tries: tries - 1, action)
        }
    }

    private func close(_ verdict: Verdict, _ seconds: Int) {
        // Every window of ours, not only the ones in the list, so none can be left covering a display.
        NSApp.windows.filter { $0 is SittingWindow }.forEach { $0.orderOut(nil) }
        windows = [:]
        if let monitor { NSEvent.removeMonitor(monitor) }
        observers.forEach(NotificationCenter.default.removeObserver)
        NSApp.presentationOptions = []
        NSCursor.unhide()
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        if !lostKeyboard, NSApp.isActive {
            if let previousApp, !previousApp.isTerminated {
                NSApp.yieldActivation(to: previousApp)
                previousApp.activate()
            } else {
                NSApp.hide(nil)  // macOS picks the next app
            }
        }
        watchdog?.stop()
        onEnd(verdict, seconds)
    }

    private func observe(_ name: Notification.Name, _ action: @escaping @MainActor (Sitting) -> Void) {
        observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) {
            [weak self] _ in
            MainActor.assumeIsolated {
                if let self { action(self) }
            }
        })
    }
}
