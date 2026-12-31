import Carbon.HIToolbox
import SwiftUI

/// Shows the button and popup beside the cursor without taking focus from the app in front.
@MainActor
final class OverlayController {
    /// Called whenever the popup goes away, so unfinished work can stop.
    var onPopupClose: (() -> Void)?

    private var button: FloatingPanel?
    private var popup: FloatingPanel?
    private var popupAnchor = NSRect.zero
    private var popupBounds = NSRect.zero
    private var monitors: [Any] = []
    private var appObserver: NSObjectProtocol?
    private let escape = HotKey(id: 2, keyCode: kVK_Escape)

    func showButton(at point: NSPoint, action: @escaping (_ buttonFrame: NSRect) -> Void) {
        close()
        let panel = FloatingPanel(content: AnyView(EnhanceButtonView { [weak self] in
            guard let self, self.popup == nil, let frame = self.button?.frame else { return }
            action(frame)
        }))
        panel.setFrameOrigin(Placement.origin(
            for: panel.frame.size, beside: Placement.anchor(for: point), in: Self.bounds(around: point)
        ))
        panel.orderFrontRegardless()
        button = panel
        startListening()

        // Until the popup opens, typing or switching apps makes the button out of date.
        // Which key was pressed is never looked at.
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.closeButtonIfAlone() }
        }) { monitors.append(monitor) }
        appObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.closeButtonIfAlone() }
        }
    }

    /// Opens the popup next to `anchor`, or updates it if it's already open.
    func showPopup(_ state: PopupState, actions: PopupActions, beside anchor: NSRect) {
        let view = AnyView(PopupView(state: state, actions: actions))
        if let popup {
            popup.update(view)
        } else {
            popup = FloatingPanel(content: view)
            popupAnchor = anchor
            popupBounds = Self.bounds(around: NSPoint(x: anchor.midX, y: anchor.midY))
            startListening()
        }
        guard let popup else { return }
        popup.setFrameOrigin(Placement.origin(
            for: popup.frame.size, beside: popupAnchor, in: popupBounds, reserving: PopupView.maxHeight
        ))
        popup.orderFrontRegardless()
    }

    func close() {
        escape.unregister()
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        if let appObserver { NSWorkspace.shared.notificationCenter.removeObserver(appObserver) }
        appObserver = nil
        button?.orderOut(nil)
        button = nil
        if popup != nil {
            popup?.orderOut(nil)
            popup = nil
            onPopupClose?()
        }
    }

    private func closeButtonIfAlone() {
        if popup == nil { close() }
    }

    private func startListening() {
        // Registering Esc keeps it from also reaching the app in front.
        escape.action = { [weak self] in self?.close() }
        escape.register()
        // SelectionMonitor reports clicks in other apps. This covers Refinr's own windows.
        guard monitors.isEmpty,
              let monitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown, handler: { [weak self] event in
                  if !(event.window is FloatingPanel) { MainActor.assumeIsolated { self?.close() } }
                  return event
              })
        else { return }
        monitors.append(monitor)
    }

    private static func bounds(around point: NSPoint) -> NSRect {
        let screen = NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) } ?? NSScreen.main
        return screen?.visibleFrame ?? .zero
    }
}
