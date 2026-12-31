import SwiftUI

struct SettingsView: View {
    @ObservedObject var state: AppState
    @ObservedObject var provider: ProviderSettingsModel

    var body: some View {
        VStack(spacing: 12) {
            card(icon: state.isTrusted ? "checkmark.circle.fill" : "hand.raised.fill",
                 title: "Accessibility",
                 detail: state.isTrusted
                    ? "Allowed. Refinr can read and replace selected text."
                    : "Refinr needs this permission to read and replace the text you select. "
                        + "Turn on Refinr in the list that opens.") {
                if !state.isTrusted {
                    Button("Allow Access") { state.requestPermission() }
                        .buttonStyle(PrimaryButtonStyle())
                }
            }
            card(icon: "sparkles", title: "AI", detail: nil) {
                ProviderSettings(preferences: .shared, model: provider)
            }
            card(icon: "wand.and.stars",
                 title: "How to use",
                 detail: "Select text with the mouse and click Enhance Prompt. "
                    + "If the button doesn't appear, press Control+Option+E.") { EmptyView() }
        }
        .padding(20)
        .frame(width: 460)
        .background(Theme.background)
        .preferredColorScheme(.dark)
    }

    private func card<Content: View>(
        icon: String, title: String, detail: String?, @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(Theme.accent)
                .frame(width: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.text)
                if let detail {
                    Text(detail)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                content().padding(.top, 5)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.border))
    }
}

@MainActor
final class SettingsWindow {
    static let shared = SettingsWindow()
    private let provider = ProviderSettingsModel()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let hosting = NSHostingController(rootView: SettingsView(state: .shared, provider: provider))
            hosting.sizingOptions = .preferredContentSize
            let window = EditableWindow(contentViewController: hosting)
            window.title = "Refinr"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.appearance = NSAppearance(named: .darkAqua)
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        if window?.isVisible != true { provider.load(Preferences.shared.provider) }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

/// Makes Command+V and similar work in text fields without relying on the Edit menu.
private final class EditableWindow: NSWindow {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if super.performKeyEquivalent(with: event) { return true }
        guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command else { return false }
        switch event.charactersIgnoringModifiers {
        case "v": return NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: self)
        case "c": return NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: self)
        case "x": return NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: self)
        case "a": return NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: self)
        case "w":
            performClose(nil)
            return true
        default: return false
        }
    }
}
