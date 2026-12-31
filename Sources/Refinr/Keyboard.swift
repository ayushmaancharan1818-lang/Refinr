import AppKit
import Carbon.HIToolbox

@MainActor
enum Keyboard {
    /// Sends Command plus one key. The hotkey may still be held down, so the event uses its own
    /// source and sets its flags explicitly: only Command counts, not the held Control+Option.
    static func pressCommand(_ character: String) {
        let fallback = character == "c" ? kVK_ANSI_C : kVK_ANSI_V
        let key = keyCode(for: character) ?? CGKeyCode(fallback)
        let source = CGEventSource(stateID: .privateState)
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: isDown)
            event?.flags = .maskCommand
            event?.post(tap: .cgSessionEventTap)
        }
    }

    /// Finds the key that types `character` in the current layout. C and V move on Dvorak, for example.
    static func keyCode(for character: String) -> CGKeyCode? {
        guard let input = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(input, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        return data.withUnsafeBytes { buffer in
            guard let layout = buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress
            else { return nil }
            for code in UInt16(0)..<128 {
                var deadKeys: UInt32 = 0
                var length = 0
                var characters = [UniChar](repeating: 0, count: 4)
                let status = UCKeyTranslate(
                    layout, code, UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()),
                    OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeys,
                    characters.count, &length, &characters
                )
                if status == noErr,
                   String(utf16CodeUnits: characters, count: length) == character {
                    return CGKeyCode(code)
                }
            }
            return nil
        }
    }
}
