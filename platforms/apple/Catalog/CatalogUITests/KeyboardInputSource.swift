import XCTest

#if os(macOS)
    import Carbon
#endif

/// Skips a test that types Latin text on macOS when the current keyboard input source cannot type it (#154).
///
/// XCTest on macOS types a character with the key that makes it in the current keyboard layout: under a layout with
/// no Latin letters (Russian), `typeText` of Latin text delivers only its spaces and `typeKey("e", modifierFlags:
/// .command)` reaches no shortcut, while Return, Tab, Space, Escape and the digits still work. `tools/apple/check.sh
/// behavior macos` selects an enabled ASCII-capable source (ABC, U.S.) for its run and the person's own again when it
/// ends (platforms/apple/README.md, "Behaviour UI tests"). A run without it, xcodebuild run by hand, or a Mac where no
/// such source is enabled, skips these tests saying why, rather than fail them. On iOS it does nothing.
@MainActor
func skipUnlessTheKeyboardTypesLatin() throws {
    #if os(macOS)
        let source = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
        func property<Value>(_ key: CFString) -> Value? {
            TISGetInputSourceProperty(source, key).flatMap {
                Unmanaged<AnyObject>.fromOpaque($0).takeUnretainedValue() as? Value
            }
        }
        guard !(property(kTISPropertyInputSourceIsASCIICapable) ?? false) else { return }
        let id: String = property(kTISPropertyInputSourceID) ?? "unknown"
        throw XCTSkip(
            "the keyboard input source \(id) cannot type Latin text, and XCTest types with its keys (#154): run "
                + "tools/apple/check.sh behavior macos, which selects an enabled ASCII-capable source for the run, or "
                + "select ABC or U.S. first; with none enabled, add one in System Settings > Keyboard > Input Sources")
    #endif
}
