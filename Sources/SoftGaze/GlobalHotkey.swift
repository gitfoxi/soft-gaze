import Carbon.HIToolbox
import SoftGazeCore

/// A hotkey that works in every app. Carbon is old, but it needs no special permission.
@MainActor final class GlobalHotkey {
    private static var onPress: (() -> Void)?
    private static var handlerInstalled = false
    private var reference: EventHotKeyRef?

    /// Nil if macOS refuses, which usually means another app has the hotkey.
    init?(_ hotkey: Hotkey, onPress: @escaping () -> Void) {
        Self.installHandler()
        let id = EventHotKeyID(signature: 0x5347_415A, id: 1)  // "SGAZ"
        let status = RegisterEventHotKey(
            hotkey.keyCode, hotkey.modifiers, id, GetApplicationEventTarget(), 0, &reference)
        guard status == noErr else { return nil }
        Self.onPress = onPress
    }

    func unregister() {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
    }

    private static func installHandler() {
        guard !handlerInstalled else { return }
        handlerInstalled = true
        var type = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            MainActor.assumeIsolated { GlobalHotkey.onPress?() }
            return noErr
        }, 1, &type, nil, nil)
    }
}
