import AppKit
import Carbon.HIToolbox

struct Selection {
    let text: String
    let app: NSRunningApplication
    /// True if the text came from the copy fallback, so the app can't be asked about it again.
    var wasCopied = false
}

enum SelectionError: LocalizedError {
    case nothingSelected, passwordField, appChanged, selectionChanged

    var errorDescription: String? {
        switch self {
        case .nothingSelected: return "No text selected."
        case .passwordField: return "Refinr doesn't read password fields."
        case .appChanged: return "You switched apps, so this can't be pasted. You can copy it instead."
        case .selectionChanged:
            return "Your selection changed, so this can't be pasted. You can copy it instead."
        }
    }
}

/// Reads the selected text in the frontmost app.
@MainActor
enum SelectionReader {
    /// `allowCopy` permits the clipboard fallback. Only the hotkey may use it.
    static func read(allowCopy: Bool) async throws -> Selection {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app != NSRunningApplication.current
        else { throw SelectionError.nothingSelected }

        let element = focusedElement(in: app)
        // Check before touching any text.
        if IsSecureEventInputEnabled() || element.map(isPasswordField) == true {
            throw SelectionError.passwordField
        }

        if let element, let text = selectedText(in: element), !text.isBlank {
            return Selection(text: text, app: app)
        }
        if allowCopy, let text = await copySelection(from: app), !text.isBlank {
            return Selection(text: text, app: app, wasCopied: true)
        }
        throw SelectionError.nothingSelected
    }

    static func isStillSelected(_ selection: Selection) -> Bool {
        if selection.wasCopied { return true }
        guard let element = focusedElement(in: selection.app), !isPasswordField(element) else { return false }
        return selectedText(in: element) == selection.text
    }

    private static func focusedElement(in app: NSRunningApplication) -> AXUIElement? {
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, 0.5)
        // Electron apps only expose their text after this. Other apps ignore it.
        AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        guard let value = attribute(kAXFocusedUIElementAttribute, of: appElement),
              CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        let element = value as! AXUIElement // Type checked above.
        AXUIElementSetMessagingTimeout(element, 0.5)
        return element
    }

    private static func selectedText(in element: AXUIElement) -> String? {
        if let text = attribute(kAXSelectedTextAttribute, of: element) as? String, !text.isEmpty {
            return text
        }
        // Web pages describe their selection with text markers instead.
        guard let range = attribute("AXSelectedTextMarkerRange", of: element) else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
            element, "AXStringForTextMarkerRange" as CFString, range, &value
        ) == .success else { return nil }
        return value as? String
    }

    private static func isPasswordField(_ element: AXUIElement) -> Bool {
        attribute(kAXSubroleAttribute, of: element) as? String == kAXSecureTextFieldSubrole
    }

    private static func attribute(_ name: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success
        else { return nil }
        return value
    }

    /// Sends Command+C, reads the result, then puts the old clipboard back.
    private static func copySelection(from app: NSRunningApplication) async -> String? {
        let pasteboard = NSPasteboard.general
        guard app.isActive, !IsSecureEventInputEnabled() else { return nil }

        let saved = ClipboardSnapshot(pasteboard)
        let before = pasteboard.changeCount
        Keyboard.pressCommand("c")
        for _ in 0..<40 where pasteboard.changeCount == before {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        guard pasteboard.changeCount != before else { return nil }
        // Some apps clear the clipboard first and add the text a moment later.
        try? await Task.sleep(nanoseconds: 50_000_000)
        let copied = pasteboard.changeCount
        let text = pasteboard.string(forType: .string)
        saved.restore(to: pasteboard, ifChangeCountIs: copied)
        return text
    }
}

private extension String {
    var isBlank: Bool { allSatisfy(\.isWhitespace) }
}
