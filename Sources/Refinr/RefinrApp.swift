import SwiftUI

@main
struct RefinrApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @ObservedObject private var state = AppState.shared

    var body: some Scene {
        MenuBarExtra {
            if let message = state.message {
                Text(message)
                Divider()
            }
            Button(state.isPaused ? "Resume" : "Pause") { state.isPaused.toggle() }
            Button("Settings…") { SettingsWindow.shared.show() }
            Divider()
            Button("Quit Refinr") { NSApp.terminate(nil) }
        } label: {
            // SF Symbols are template images, so macOS tints this for the menu bar.
            Image(systemName: state.isPaused ? "pause.circle" : "wand.and.stars")
                .accessibilityLabel("Refinr")
        }
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { SettingsWindow.shared.show() }.keyboardShortcut(",")
            }
            CommandGroup(replacing: .newItem) {}
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        quitOtherCopies()
        AppState.shared.start()
        SettingsWindow.shared.show()
    }

    /// Two copies, such as an old and a new version, would both show a button. The newest one wins.
    private func quitOtherCopies() {
        guard let id = Bundle.main.bundleIdentifier else { return }
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: id)
        where app != .current {
            app.terminate()
        }
    }

    /// Clicking the Dock icon opens the window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        SettingsWindow.shared.show()
        return false
    }

    /// Refinr keeps working after its window is closed.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
