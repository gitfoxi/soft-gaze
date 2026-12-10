import Carbon.HIToolbox

/// What a key means during a sitting, or nil for keys that do nothing.
/// Keys are matched by position, not character, so a Japanese input method doesn't matter.
public func verdict(forKeyCode keyCode: Int, withModifiers: Bool) -> Verdict? {
    if withModifiers { return nil }
    switch keyCode {
    case kVK_ANSI_K: return .keep
    case kVK_ANSI_X: return .drop
    case kVK_Escape: return Verdict.none
    default: return nil
    }
}
