// The Mac's keyboard input source, for tools/apple/check.sh behavior macos (#154). XCTest on macOS types a character
// with the key that makes it in the current keyboard layout: under a layout with no Latin letters (Russian), typeText
// of Latin text delivers only its spaces, and ⌘E reaches no shortcut. The script selects an ASCII-capable source for
// the run and the person's own again when it ends. Only sources the person has enabled are listed or selected:
// nothing is installed or enabled, and no setting is changed but which enabled source is the current one, the same
// choice as the input menu in the menu bar.
//
//   input-source current       the ID of the current keyboard input source
//   input-source ascii         the ID of the ASCII-capable keyboard layout to type with: the current source when it is
//                              ASCII-capable, else the one the system keeps as the last ASCII-capable layout used, when
//                              it is enabled, else the first enabled one; exit 3 when none is enabled
//   input-source select <id>   asks the system to select the enabled source <id>; exit 1 when it is not enabled or
//                              the system refuses. Whether it took is for a fresh `current` to say: this process
//                              reads its own choice back at once even when the system's stays as it was (measured
//                              on 2026-11-30 with the screen locked; on an unlocked one it switches), so check.sh
//                              asks a new process
//   input-source enabled       every enabled keyboard source: its ID, `ascii` or `-`, its name
//
// Compiled by check.sh into .build/tools/input-source, again when this file changes.
import Carbon
import Foundation

func property<Value>(_ source: TISInputSource, _ key: CFString) -> Value? {
    guard let pointer = TISGetInputSourceProperty(source, key) else { return nil }
    return Unmanaged<AnyObject>.fromOpaque(pointer).takeUnretainedValue() as? Value
}

func identifier(_ source: TISInputSource) -> String { property(source, kTISPropertyInputSourceID) ?? "" }

func isASCIICapable(_ source: TISInputSource) -> Bool {
    property(source, kTISPropertyInputSourceIsASCIICapable) ?? false
}

func isKeyboardLayout(_ source: TISInputSource) -> Bool {
    (property(source, kTISPropertyInputSourceType) as String?) == (kTISTypeKeyboardLayout as String)
}

func current() -> TISInputSource { TISCopyCurrentKeyboardInputSource().takeRetainedValue() }

/// The keyboard sources the person has enabled that can be selected: keyboard layouts and input methods.
func enabled() -> [TISInputSource] {
    let filter =
        [
            kTISPropertyInputSourceCategory: kTISCategoryKeyboardInputSource!,
            kTISPropertyInputSourceIsSelectCapable: true,
        ] as CFDictionary
    guard let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource] else {
        return []
    }
    return list
}

func fail(_ message: String, status: Int32 = 1) -> Never {
    FileHandle.standardError.write(Data("input-source: \(message)\n".utf8))
    exit(status)
}

let arguments = CommandLine.arguments.dropFirst()
switch (arguments.first, arguments.count) {
case ("current", 1):
    print(identifier(current()))
case ("ascii", 1):
    let now = current()
    if isASCIICapable(now) {
        print(identifier(now))
        break
    }
    let sources = enabled().filter(isASCIICapable)
    let recent = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue()
    if let recent, sources.contains(where: { identifier($0) == identifier(recent) }) {
        print(identifier(recent))
    } else if let first = sources.first(where: isKeyboardLayout) ?? sources.first {
        print(identifier(first))
    } else {
        fail("no ASCII-capable keyboard input source is enabled", status: 3)
    }
case ("select", 2):
    let wanted = arguments.last!
    guard let source = enabled().first(where: { identifier($0) == wanted }) else {
        fail("\(wanted) is not an enabled keyboard input source")
    }
    let status = TISSelectInputSource(source)
    guard status == noErr else { fail("selecting \(wanted) failed: OSStatus \(status)") }
    // A moment for the request to leave the process before it exits.
    RunLoop.current.run(until: Date().addingTimeInterval(0.2))
case ("enabled", 1):
    for source in enabled() {
        let name: String = property(source, kTISPropertyLocalizedName) ?? ""
        print("\(identifier(source))\t\(isASCIICapable(source) ? "ascii" : "-")\t\(name)")
    }
default:
    fail("usage: input-source current | ascii | select <id> | enabled", status: 2)
}
