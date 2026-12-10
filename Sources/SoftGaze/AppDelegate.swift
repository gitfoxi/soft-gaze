import AppKit
import SoftGazeCore

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    private let folder = URL.applicationSupportDirectory.appending(path: "SoftGaze")
    private lazy var configFile = folder.appending(path: "config.json")
    private lazy var log = VerdictLog(url: folder.appending(path: "verdicts.tsv"))
    private lazy var menu = Menu(onStart: { [weak self] in self?.startSitting() })
    private var config = Config(scenesDir: builtInScenesDir())
    private var hotkey: GlobalHotkey?
    private var hotkeyText = ""
    private var sitting: Sitting?
    /// The last app in front that wasn't this one, to go back to after a sitting.
    private var lastOtherApp: NSRunningApplication?
    private var nudgeFile: NudgeFile?
    private var nudgeTimer: Timer?
    private var remoteWatchers: [RemoteWatcher] = []
    private var chime: NSSound?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // The hooks only touch the nudge file; the folder has to be there for them.
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        noteFrontApp(NSWorkspace.shared.frontmostApplication)
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.noteFrontApp(app) }
        }
        startSitting()
    }

    private func noteFrontApp(_ app: NSRunningApplication?) {
        if let app, app != .current, sitting == nil { lastOtherApp = app }
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopListening()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        startSitting()
        return false
    }

    private func startSitting() {
        guard sitting == nil else { return }
        readConfig()
        let badLines = log.badLineCount()
        if log.isUnreadable() {
            menu.setProblem("Can't read verdicts.tsv, so dropped scenes may come up", for: "verdicts")
        } else {
            menu.setProblem(
                badLines == 0 ? nil : "verdicts.tsv: skipped \(badLines) unreadable line(s)", for: "verdicts")
        }
        let scenes = listScenes(in: URL(filePath: config.scenesDir))
        var generator = SystemRandomNumberGenerator()
        guard let scene = pickScene(
            from: scenes, dropped: log.dropped(), last: log.lastScene(), using: &generator)
        else {
            menu.setProblem("No scenes in \(config.scenesDir)", for: "scenes")
            return
        }
        menu.setProblem(nil, for: "scenes")

        let sitting = Sitting(scene: scene, config: config, returnTo: lastOtherApp) { [weak self] verdict, seconds in
            self?.sittingEnded(scene, verdict, seconds)
        }
        self.sitting = sitting
        sitting.start()
        listenForNudges()
        runTestHooks(on: sitting)
    }

    private func listenForNudges() {
        nudgeFile = NudgeFile(url: folder.appending(path: "nudge"))
        nudgeTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                if self?.nudgeFile?.check() == true { self?.nudge() }
            }
        }
        menu.setProblem(nil, for: "watch")
        var unreachable: [String] = []
        remoteWatchers = config.watch.map { host in
            RemoteWatcher(host: host, onNudge: { [weak self] in self?.nudge() }, onFailure: { [weak self] host in
                unreachable.append(host)
                self?.menu.setProblem("Can't reach \(unreachable.joined(separator: ", "))", for: "watch")
            })
        }
        remoteWatchers.forEach { $0.start() }
    }

    private func stopListening() {
        nudgeTimer?.invalidate()
        nudgeTimer = nil
        remoteWatchers.forEach { $0.stop() }
        remoteWatchers = []
    }

    /// Claude needs you: warm the scene, once per sitting.
    private func nudge() {
        guard let sitting, sitting.warm() else { return }
        if config.chime {
            chime = NSSound(data: chimeWAV())
            chime?.play()
        }
    }

    private func sittingEnded(_ scene: String, _ verdict: Verdict, _ seconds: Int) {
        stopListening()
        menu.setProblem(
            sitting?.lostKeyboard == true ? "Last sitting closed: another app held the keyboard" : nil,
            for: "keyboard")
        sitting = nil
        do {
            try log.append(scene: scene, verdict: verdict, seconds: seconds, date: .now)
            menu.setProblem(nil, for: "saving")
        } catch {
            menu.setProblem("Couldn't save the verdict: \(error.localizedDescription)", for: "saving")
        }
    }

    /// Read before every sitting, so edits to the file need no restart.
    private func readConfig() {
        do {
            config = try Config.load(from: configFile, defaultScenesDir: builtInScenesDir())
            menu.setProblem(nil, for: "config")
            menu.onChimeToggle = { [weak self] in self?.toggleChime() }
        } catch {
            config = Config(scenesDir: builtInScenesDir())
            menu.setProblem("Can't read config.json, using defaults", for: "config")
            menu.onChimeToggle = nil
        }
        menu.chimeOn = config.chime
        registerHotkey()
    }

    private func registerHotkey() {
        guard hotkey == nil || hotkeyText != config.hotkey else { return }
        hotkey?.unregister()
        hotkey = nil
        hotkeyText = config.hotkey
        guard let parsed = Hotkey(config.hotkey) else {
            menu.setProblem("Don't understand the hotkey \"\(config.hotkey)\"", for: "hotkey")
            return
        }
        hotkey = GlobalHotkey(parsed) { [weak self] in
            guard let self else { return }
            if let sitting { sitting.end(.none) } else { startSitting() }
        }
        menu.setProblem(hotkey == nil ? "Another app is using \(config.hotkey)" : nil, for: "hotkey")
    }

    private func toggleChime() {
        // From the file, not from memory, so hand edits since the last sitting survive.
        guard var latest = try? Config.load(from: configFile, defaultScenesDir: builtInScenesDir()) else {
            menu.setProblem("Can't read config.json, using defaults", for: "config")
            menu.onChimeToggle = nil
            return
        }
        latest.chime.toggle()
        do {
            try latest.save(to: configFile)
            config = latest
            menu.chimeOn = latest.chime
        } catch {
            menu.setProblem("Couldn't save config.json: \(error.localizedDescription)", for: "saving")
        }
    }

    /// For trying the app out: SOFTGAZE_AUTOCLOSE=<seconds>, and SOFTGAZE_TEST_HANG=1 to test the watchdog.
    private func runTestHooks(on sitting: Sitting) {
        let environment = ProcessInfo.processInfo.environment
        if let seconds = environment["SOFTGAZE_AUTOCLOSE"].flatMap(Double.init) {
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak sitting] in
                FileHandle.standardError.write(Data("\(sitting?.status ?? "sitting already over")\n".utf8))
                sitting?.end(.none)
            }
        }
        if environment["SOFTGAZE_TEST_HANG"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { Thread.sleep(forTimeInterval: 60) }
        }
    }
}
