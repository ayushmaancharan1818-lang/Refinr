import SwiftUI

/// A borderless panel that never activates Refinr, so the other app keeps its selection.
final class FloatingPanel: NSPanel {
    private let hostingView: ClickThroughHostingView

    init(content: AnyView) {
        hostingView = ClickThroughHostingView(rootView: content)
        super.init(
            contentRect: NSRect(origin: .zero, size: hostingView.fittingSize),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        contentView = hostingView
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        appearance = NSAppearance(named: .darkAqua)
    }

    func update(_ content: AnyView) {
        hostingView.rootView = content
        hostingView.layoutSubtreeIfNeeded()
        setContentSize(hostingView.fittingSize)
        invalidateShadow()
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Makes the first click press a button, even though Refinr isn't the active app.
private final class ClickThroughHostingView: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

enum Placement {
    private static let gap: CGFloat = 8
    private static let margin: CGFloat = 4

    /// The cursor as an anchor, shifted right so nothing opens directly under it.
    static func anchor(for point: NSPoint) -> NSRect {
        NSRect(x: point.x + 10, y: point.y, width: 0, height: 0)
    }

    /// Below `anchor`, or above it if there's no room, always fully inside `bounds`.
    /// `reserving` is the tallest the panel may become, so it doesn't change sides as it grows.
    static func origin(
        for size: NSSize, beside anchor: NSRect, in bounds: NSRect, reserving height: CGFloat = 0
    ) -> NSPoint {
        let needed = max(size.height, height) + gap + margin
        let roomBelow = anchor.minY - bounds.minY
        let roomAbove = bounds.maxY - anchor.maxY
        let goesBelow = roomBelow >= needed || roomBelow >= roomAbove
        let y = goesBelow ? anchor.minY - gap - size.height : anchor.maxY + gap
        return NSPoint(
            x: max(bounds.minX + margin, min(anchor.minX, bounds.maxX - margin - size.width)),
            y: max(bounds.minY + margin, min(y, bounds.maxY - margin - size.height))
        )
    }
}
