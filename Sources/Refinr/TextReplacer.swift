import AppKit
import Carbon.HIToolbox

/// Replaces the selection by pasting, then restores the clipboard.
@MainActor
enum TextReplacer {
    /// Makes sure pasting would replace the text the user selected, and nothing else.
    static func check(_ selection: Selection) throws {
        guard selection.app.isActive else { throw SelectionError.appChanged }
        guard !IsSecureEventInputEnabled() else { throw SelectionError.passwordField }
        guard SelectionReader.isStillSelected(selection) else { throw SelectionError.selectionChanged }
    }

    static func replace(with text: String) async {
        let pasteboard = NSPasteboard.general
        let saved = ClipboardSnapshot(pasteboard)
        let written = ClipboardSnapshot.writeTemporary(text, to: pasteboard)
        Keyboard.pressCommand("v")
        // Apps don't report when a paste is done. Restoring too soon would paste the old contents.
        try? await Task.sleep(nanoseconds: 600_000_000)
        saved.restore(to: pasteboard, ifChangeCountIs: written)
    }
}
