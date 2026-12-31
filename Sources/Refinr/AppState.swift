import AppKit
import Carbon.HIToolbox

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published var isPaused = false {
        didSet {
            registerHotKey()
            updateMonitor()
        }
    }
    @Published private(set) var isTrusted = AXIsProcessTrusted()
    /// A problem to show at the top of the menu.
    @Published private(set) var message: String?

    private let hotKey = HotKey(id: 1, keyCode: kVK_ANSI_E, modifiers: controlKey | optionKey)
    private let monitor = SelectionMonitor()
    private let overlay = OverlayController()
    private var work: Task<Void, Never>?
    private var isPasting = false
    private var permissionTimer: Timer?

    func start() {
        hotKey.action = { [weak self] in self?.hotKeyPressed() }
        registerHotKey()
        overlay.onPopupClose = { [weak self] in self?.work?.cancel() }
        monitor.onMouseDown = { [weak self] in self?.overlay.close() }
        monitor.onSelection = { [weak self] selection, point in
            guard let self, !self.isPasting else { return }
            self.overlay.showButton(at: point) { [weak self] buttonFrame in
                self?.enhance(beside: buttonFrame) { selection }
            }
        }
        updateMonitor()
        // macOS sends no notification when this permission changes, so check now and then.
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            Task { @MainActor in AppState.shared.refreshPermission() }
        }
    }

    // MARK: - Permission and shortcut

    func refreshPermission() {
        let trusted = AXIsProcessTrusted()
        if trusted != isTrusted {
            isTrusted = trusted
            updateMonitor()
        }
    }

    func requestPermission() {
        // Adds Refinr to the Accessibility list and shows the system prompt.
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    /// Stays registered while paused. Otherwise the keys reach the app in front,
    /// which can type over the selected text.
    private func registerHotKey() {
        message = hotKey.register() ? nil : "Control+Option+E is used by another app"
    }

    private func updateMonitor() {
        if isTrusted && !isPaused {
            monitor.start()
        } else {
            monitor.stop()
            overlay.close()
        }
    }

    private func hotKeyPressed() {
        guard !isPaused, !isPasting else { return }
        monitor.cancelRead()
        overlay.close()
        refreshPermission()
        guard isTrusted else {
            SettingsWindow.shared.show()
            return
        }
        enhance(beside: Placement.anchor(for: NSEvent.mouseLocation)) {
            try await SelectionReader.read(allowCopy: true)
        }
    }

    // MARK: - Enhancing

    private func enhance(beside anchor: NSRect, _ getSelection: @escaping () async throws -> Selection) {
        work?.cancel()
        work = Task {
            var actions = PopupActions()
            actions.cancel = { self.overlay.close() }
            actions.openSettings = {
                self.overlay.close()
                SettingsWindow.shared.show()
            }
            actions.copy = { text in
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
                self.overlay.close()
            }
            let copyActions = actions
            do {
                // Read first: the popup must not appear before the copy fallback has run.
                let selection = try await getSelection()
                try Task.checkCancellation()
                actions.tryAgain = { self.enhance(beside: anchor) { selection } }
                actions.paste = { text in
                    self.paste(text, over: selection, beside: anchor, actions: copyActions)
                }
                let preferences = Preferences.shared
                overlay.showPopup(
                    .loading(provider: preferences.provider.name), actions: actions, beside: anchor
                )
                let provider = preferences.provider.name
                let slowNotice = Task {
                    try await Task.sleep(nanoseconds: 12_000_000_000)
                    overlay.showPopup(
                        .loading(provider: provider, isSlow: true), actions: actions, beside: anchor
                    )
                }
                defer { slowNotice.cancel() }
                let text = try await withTaskCancellationHandler {
                    try await preferences.enhance(selection.text)
                } onCancel: {
                    slowNotice.cancel()
                }
                slowNotice.cancel()
                try Task.checkCancellation()
                overlay.showPopup(.result(text), actions: actions, beside: anchor)
            } catch {
                // Closing the popup cancels the work. Don't reopen it to say so.
                if Task.isCancelled || error is CancellationError { return }
                overlay.showPopup(
                    .failed(error.localizedDescription, fix: Self.fix(for: error)),
                    actions: actions, beside: anchor
                )
            }
        }
    }

    private static func fix(for error: Error) -> PopupFix? {
        guard let error = error as? ProviderError else { return nil }
        if error.isFixedInSettings { return .openSettings }
        return error == .textTooLong ? nil : .tryAgain
    }

    private func paste(_ text: String, over selection: Selection, beside anchor: NSRect, actions: PopupActions) {
        guard !isPasting else { return }
        do {
            try TextReplacer.check(selection)
        } catch {
            overlay.showPopup(
                .cannotPaste(text, reason: error.localizedDescription), actions: actions, beside: anchor
            )
            return
        }
        overlay.close()
        isPasting = true
        Task {
            await TextReplacer.replace(with: text)
            isPasting = false
        }
    }
}
