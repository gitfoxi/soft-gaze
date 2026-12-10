import Carbon.HIToolbox

/// A hotkey written like "ctrl+opt+t", as the codes macOS wants.
public struct Hotkey: Equatable, Sendable {
    public let keyCode: UInt32
    public let modifiers: UInt32

    private static let modifierMasks = ["ctrl": controlKey, "opt": optionKey, "cmd": cmdKey, "shift": shiftKey]

    private static let letterCodes = [
        "a": kVK_ANSI_A, "b": kVK_ANSI_B, "c": kVK_ANSI_C, "d": kVK_ANSI_D, "e": kVK_ANSI_E,
        "f": kVK_ANSI_F, "g": kVK_ANSI_G, "h": kVK_ANSI_H, "i": kVK_ANSI_I, "j": kVK_ANSI_J,
        "k": kVK_ANSI_K, "l": kVK_ANSI_L, "m": kVK_ANSI_M, "n": kVK_ANSI_N, "o": kVK_ANSI_O,
        "p": kVK_ANSI_P, "q": kVK_ANSI_Q, "r": kVK_ANSI_R, "s": kVK_ANSI_S, "t": kVK_ANSI_T,
        "u": kVK_ANSI_U, "v": kVK_ANSI_V, "w": kVK_ANSI_W, "x": kVK_ANSI_X, "y": kVK_ANSI_Y,
        "z": kVK_ANSI_Z,
    ]

    /// Nil unless the text is one or more modifiers followed by one letter.
    public init?(_ text: String) {
        let parts = text.lowercased().split(separator: "+", omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 2, let key = Self.letterCodes[parts.last!] else { return nil }
        var mask = 0
        for part in parts.dropLast() {
            guard let modifier = Self.modifierMasks[part] else { return nil }
            mask |= modifier
        }
        keyCode = UInt32(key)
        modifiers = UInt32(mask)
    }
}
