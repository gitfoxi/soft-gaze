import AppKit

/// The eye in the menu bar.
@MainActor final class Menu: NSObject {
    var chimeOn = false { didSet { rebuild() } }
    /// Nil while the config file can't be read, because saving would overwrite it.
    var onChimeToggle: (() -> Void)? { didSet { rebuild() } }

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let onStart: () -> Void
    private var problems: [String: String] = [:]

    init(onStart: @escaping () -> Void) {
        self.onStart = onStart
        super.init()
        rebuild()
    }

    /// Shows a problem, or clears it with nil. Each key holds one problem.
    func setProblem(_ text: String?, for key: String) {
        problems[key] = text
        rebuild()
    }

    private func rebuild() {
        item.button?.image = NSImage(
            systemSymbolName: problems.isEmpty ? "eye" : "eye.trianglebadge.exclamationmark",
            accessibilityDescription: "Soft Gaze")
        let menu = NSMenu()
        menu.autoenablesItems = false
        add("Start", #selector(start), to: menu)
        let chime = add("Chime", #selector(toggleChime), to: menu)
        chime.state = chimeOn ? .on : .off
        chime.isEnabled = onChimeToggle != nil
        if !problems.isEmpty {
            menu.addItem(.separator())
            for key in problems.keys.sorted() {
                add(problems[key]!, nil, to: menu).isEnabled = false
            }
        }
        menu.addItem(.separator())
        add("Quit Soft Gaze", #selector(quit), to: menu)
        item.menu = menu
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector?, to menu: NSMenu) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self
        menu.addItem(entry)
        return entry
    }

    @objc private func start() { onStart() }
    @objc private func toggleChime() { onChimeToggle?() }
    @objc private func quit() { NSApp.terminate(nil) }
}
