import AppKit

/// Covers one display: the scene, then the warming tint, the resting spot and the key hint on top.
/// It's a panel that can take the keyboard even when macOS won't bring the app to the front.
final class SittingWindow: NSPanel {
    private let scene: String
    private let scenesDir: URL
    private let seed: UInt32
    private var sceneView: SceneView?
    private let tint = NSView()

    /// `isMain` is the display being looked at; only it shows the spot and the hint.
    init(screen: NSScreen, scene: String, scenesDir: URL, seed: UInt32, isMain: Bool) {
        self.scene = scene
        self.scenesDir = scenesDir
        self.seed = seed
        super.init(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
            defer: false)
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        backgroundColor = .black
        hasShadow = false
        alphaValue = 0
        // The highest level there is: above the menu bar, the Dock and notifications.
        level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let content = NSView(frame: NSRect(origin: .zero, size: screen.frame.size))
        content.wantsLayer = true
        contentView = content

        tint.frame = content.bounds
        tint.autoresizingMask = [.width, .height]
        tint.wantsLayer = true
        tint.layer?.backgroundColor = CGColor(red: 1.0, green: 0.55, blue: 0.15, alpha: 1)
        tint.alphaValue = 0
        content.addSubview(tint)
        if isMain { addSpotAndHint(to: content) }
        showScene()
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    /// Follows a display that moved or changed size. Scenes draw once, so a new size needs a reload.
    func fit(_ screen: NSScreen) {
        let resized = frame.size != screen.frame.size
        setFrame(screen.frame, display: true)
        if resized { showScene() }
    }

    func fadeIn() {
        orderFrontRegardless()
        fade(self, to: 1, seconds: 2)
    }

    /// Warms the scene and leaves it warm.
    func warm(seconds: Double) {
        fade(tint, to: 0.22, seconds: seconds)
    }

    /// The scene starts hidden, leaving black, and fades in when it has loaded. A broken one stays black.
    private func showScene() {
        guard let content = contentView else { return }
        sceneView?.removeFromSuperview()
        let view = makeSceneView(frame: content.bounds, scenesDir: scenesDir, seed: seed)
        view.autoresizingMask = [.width, .height]
        view.alphaValue = 0
        content.addSubview(view, positioned: .below, relativeTo: tint)
        view.onLoaded = { [weak view] error in
            if let view, error == nil { fade(view, to: 1, seconds: 2) }
        }
        sceneView = view
        loadScene(scene, in: view, scenesDir: scenesDir)
    }

    private func addSpotAndHint(to content: NSView) {
        let size = 10.0
        let spot = NSView(frame: NSRect(
            x: content.bounds.midX - size / 2, y: content.bounds.midY - size / 2, width: size, height: size))
        spot.autoresizingMask = [.minXMargin, .maxXMargin, .minYMargin, .maxYMargin]
        spot.wantsLayer = true
        spot.layer?.cornerRadius = size / 2
        spot.layer?.backgroundColor = CGColor(gray: 1, alpha: 0.25)
        content.addSubview(spot)

        let hint = NSTextField(labelWithString: "Esc leave · k keep · x drop")
        hint.font = .systemFont(ofSize: 15)
        hint.textColor = NSColor(white: 1, alpha: 0.45)
        hint.sizeToFit()
        hint.setFrameOrigin(NSPoint(x: content.bounds.midX - hint.frame.width / 2, y: content.bounds.height * 0.12))
        hint.autoresizingMask = [.minXMargin, .maxXMargin, .maxYMargin]
        content.addSubview(hint)
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak hint] in
            if let hint { fade(hint, to: 0, seconds: 1) }
        }
    }
}

@MainActor func fade(_ view: NSView, to alpha: Double, seconds: Double) {
    NSAnimationContext.runAnimationGroup { context in
        context.duration = seconds
        context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        view.animator().alphaValue = alpha
    }
}

@MainActor func fade(_ window: NSWindow, to alpha: Double, seconds: Double) {
    NSAnimationContext.runAnimationGroup { context in
        context.duration = seconds
        context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        window.animator().alphaValue = alpha
    }
}
