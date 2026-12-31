import AppKit

/// Watches for mouse selections in other apps.
@MainActor
final class SelectionMonitor {
    var onMouseDown: (() -> Void)?
    var onSelection: ((Selection, NSPoint) -> Void)?

    private var monitors: [Any] = []
    private var mouseDownPoint = NSPoint.zero
    private var readTask: Task<Void, Never>?

    func start() {
        guard monitors.isEmpty else { return }
        // Global monitors only see clicks in other apps, never clicks on Refinr's own button.
        let down = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.mouseDown() }
        }
        let up = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp) { [weak self] event in
            let clicks = event.clickCount
            let shift = event.modifierFlags.contains(.shift)
            MainActor.assumeIsolated { self?.mouseUp(clicks: clicks, shift: shift) }
        }
        monitors = [down, up].compactMap { $0 }
    }

    func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        cancelRead()
    }

    func cancelRead() {
        readTask?.cancel()
        readTask = nil
    }

    private func mouseDown() {
        cancelRead()
        mouseDownPoint = NSEvent.mouseLocation
        onMouseDown?()
    }

    private func mouseUp(clicks: Int, shift: Bool) {
        let point = NSEvent.mouseLocation
        let dragged = hypot(point.x - mouseDownPoint.x, point.y - mouseDownPoint.y) > 4
        // A plain click clears a selection. Only these can make one.
        guard dragged || clicks >= 2 || shift else { return }

        cancelRead()
        readTask = Task { [weak self] in
            // Apps update their selection just after the mouse-up. Electron apps also need
            // a moment the first time, while they turn on accessibility.
            for delay: UInt64 in [60, 120, 250, 400] {
                try? await Task.sleep(nanoseconds: delay * 1_000_000)
                guard !Task.isCancelled else { return }
                do {
                    let selection = try await SelectionReader.read(allowCopy: false)
                    guard !Task.isCancelled else { return }
                    self?.onSelection?(selection, point)
                    return
                } catch SelectionError.nothingSelected {
                    continue
                } catch {
                    return
                }
            }
        }
    }
}
