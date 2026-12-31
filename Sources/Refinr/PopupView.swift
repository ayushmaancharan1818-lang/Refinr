import SwiftUI

enum PopupState: Equatable {
    case loading(provider: String, isSlow: Bool = false)
    case result(String)
    case failed(String, fix: PopupFix?)
    /// The prompt is ready but can't be pasted, so offer to copy it.
    case cannotPaste(String, reason: String)
}

enum PopupFix: Equatable { case openSettings, tryAgain }

struct PopupActions {
    var cancel: () -> Void = {}
    var paste: (String) -> Void = { _ in }
    var copy: (String) -> Void = { _ in }
    var openSettings: () -> Void = {}
    var tryAgain: () -> Void = {}
}

struct PopupView: View {
    static let width: CGFloat = 380
    static let maxTextHeight: CGFloat = 260
    /// The tallest the popup can get. Used to choose a side with enough room.
    static let maxHeight: CGFloat = maxTextHeight + 130

    let state: PopupState
    let actions: PopupActions

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            content
            HStack(spacing: 8) {
                Spacer()
                Button("Cancel", action: actions.cancel).buttonStyle(SecondaryButtonStyle())
                primaryButton
            }
        }
        .padding(14)
        .frame(width: Self.width)
        .background(Theme.background)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.border))
    }

    @ViewBuilder private var content: some View {
        switch state {
        case .loading(let provider, let isSlow):
            HStack(alignment: .top, spacing: 10) {
                ProgressView().controlSize(.small)
                Text(isSlow
                    ? "Still waiting for \(provider). If this keeps happening, choose a faster model in Settings."
                    : "Enhancing with \(provider)…")
                    .foregroundColor(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.system(size: 13))
            .padding(.vertical, 6)
        case .result(let text):
            promptText(text)
        case .failed(let message, _):
            notice(message)
        case .cannotPaste(let text, let reason):
            promptText(text)
            notice(reason)
        }
    }

    @ViewBuilder private var primaryButton: some View {
        switch state {
        case .loading:
            Button("Paste") {}.buttonStyle(PrimaryButtonStyle()).disabled(true)
        case .result(let text):
            Button("Paste") { actions.paste(text) }.buttonStyle(PrimaryButtonStyle())
        case .cannotPaste(let text, _):
            Button("Copy") { actions.copy(text) }.buttonStyle(PrimaryButtonStyle())
        case .failed(_, .openSettings?):
            Button("Open Settings", action: actions.openSettings).buttonStyle(PrimaryButtonStyle())
        case .failed(_, .tryAgain?):
            Button("Try Again", action: actions.tryAgain).buttonStyle(PrimaryButtonStyle())
        case .failed(_, nil):
            EmptyView()
        }
    }

    private func promptText(_ text: String) -> some View {
        ScrollView {
            Text(text)
                .font(.system(size: 13))
                .foregroundColor(Theme.text)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
        }
        .frame(height: Self.height(of: text))
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.border))
    }

    private func notice(_ message: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.circle")
                .foregroundColor(Theme.accent)
                .accessibilityHidden(true)
            Text(message)
                .foregroundColor(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 13))
        .padding(.vertical, 4)
    }

    /// Short prompts get a small popup. Long ones stop growing and scroll.
    static func height(of text: String) -> CGFloat {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 2
        // The popup's padding, the text's padding, and room for an always-visible scroll bar.
        let available = width - 28 - 24 - 16
        let bounds = (text as NSString).boundingRect(
            with: NSSize(width: available, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: NSFont.systemFont(ofSize: 13), .paragraphStyle: style]
        )
        return min(ceil(bounds.height) + 24 + 6, maxTextHeight)
    }
}
