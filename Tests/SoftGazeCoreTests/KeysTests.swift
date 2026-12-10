import Carbon.HIToolbox
import Testing
@testable import SoftGazeCore

@Test func onlyThePlainKeysLeave() {
    #expect(verdict(forKeyCode: kVK_ANSI_K, withModifiers: false) == .keep)
    #expect(verdict(forKeyCode: kVK_ANSI_X, withModifiers: false) == .drop)
    #expect(verdict(forKeyCode: kVK_Escape, withModifiers: false) == Verdict.none)
    #expect(verdict(forKeyCode: kVK_Space, withModifiers: false) == nil)
    #expect(verdict(forKeyCode: kVK_ANSI_X, withModifiers: true) == nil)
    #expect(verdict(forKeyCode: kVK_ANSI_K, withModifiers: true) == nil)
}
