import SwiftUI
import XCTest
@testable import Refinr

@MainActor
final class RefinrTests: XCTestCase {
    // A private pasteboard, so tests never touch the real clipboard.
    private let pasteboard = NSPasteboard.withUniqueName()

    override func tearDown() { pasteboard.releaseGlobally() }

    func testRestoresTextAndFormatting() {
        let item = NSPasteboardItem()
        item.setString("hello", forType: .string)
        item.setData(Data([1, 2, 3]), forType: .rtf)
        pasteboard.clearContents()
        pasteboard.writeObjects([item])

        let saved = ClipboardSnapshot(pasteboard)
        let written = ClipboardSnapshot.writeTemporary("TEMP", to: pasteboard)
        XCTAssertEqual(pasteboard.string(forType: .string), "TEMP")
        saved.restore(to: pasteboard, ifChangeCountIs: written)

        XCTAssertEqual(pasteboard.string(forType: .string), "hello")
        XCTAssertEqual(pasteboard.data(forType: .rtf), Data([1, 2, 3]))
    }

    func testRestoresEmptyClipboard() {
        pasteboard.clearContents()
        let saved = ClipboardSnapshot(pasteboard)
        let written = ClipboardSnapshot.writeTemporary("TEMP", to: pasteboard)
        saved.restore(to: pasteboard, ifChangeCountIs: written)
        XCTAssertNil(pasteboard.string(forType: .string))
    }

    func testKeepsNewerCopy() {
        let saved = ClipboardSnapshot(pasteboard)
        let written = ClipboardSnapshot.writeTemporary("TEMP", to: pasteboard)
        pasteboard.clearContents()
        pasteboard.setString("newer", forType: .string)
        saved.restore(to: pasteboard, ifChangeCountIs: written)
        XCTAssertEqual(pasteboard.string(forType: .string), "newer")
    }

    func testPanelsStayOnScreen() {
        let button = NSSize(width: 130, height: 28)
        let popup = NSSize(width: PopupView.width, height: PopupView.maxHeight)
        // The second screen sits to the left, so its coordinates are negative.
        for bounds in [NSRect(x: 0, y: 60, width: 1440, height: 800),
                       NSRect(x: -1920, y: -200, width: 1920, height: 1080)] {
            for x in [bounds.minX, bounds.midX, bounds.maxX] {
                for y in [bounds.minY, bounds.midY, bounds.maxY] {
                    let point = NSPoint(x: x, y: y)
                    let buttonFrame = NSRect(origin: Placement.origin(
                        for: button, beside: Placement.anchor(for: point), in: bounds
                    ), size: button)
                    let popupFrame = NSRect(origin: Placement.origin(
                        for: popup, beside: buttonFrame, in: bounds, reserving: PopupView.maxHeight
                    ), size: popup)
                    XCTAssertTrue(bounds.contains(buttonFrame), "\(point) gave \(buttonFrame)")
                    XCTAssertTrue(bounds.contains(popupFrame), "\(point) gave \(popupFrame)")
                    XCTAssertFalse(buttonFrame.contains(point), "covers the cursor at \(point)")
                }
            }
        }
    }

    func testPopupKeepsItsSideWhileGrowing() {
        let bounds = NSRect(x: 0, y: 0, width: 1440, height: 900)
        let anchor = NSRect(x: 500, y: 200, width: 130, height: 28)
        for height in [CGFloat(90), PopupView.maxHeight] {
            let origin = Placement.origin(
                for: NSSize(width: 380, height: height), beside: anchor, in: bounds,
                reserving: PopupView.maxHeight
            )
            XCTAssertGreaterThan(origin.y, anchor.maxY)
        }
    }

    func testPanelNeverTakesFocusAndResizes() {
        let panel = FloatingPanel(content: AnyView(PopupView(state: .loading(provider: "Claude"), actions: .init())))
        XCTAssertFalse(panel.canBecomeKey)
        XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel))
        XCTAssertEqual(panel.contentView?.acceptsFirstMouse(for: nil), true)
        let small = panel.frame.height
        let long = String(repeating: "A long line of text for the popup. ", count: 200)
        panel.update(AnyView(PopupView(state: .result(long), actions: .init())))
        XCTAssertGreaterThan(panel.frame.height, small + 100)
        XCTAssertLessThanOrEqual(panel.frame.height, PopupView.maxHeight)
        XCTAssertEqual(panel.frame.width, PopupView.width)
    }

    /// Set REFINR_SNAPSHOT=/path/to/folder to save pictures of the interface.
    func testInterfaceRenders() throws {
        let long = (1...14).map { "\($0). Describe the goal, the audience and the format you want." }
            .joined(separator: "\n")
        let states: [(String, PopupState)] = [
            ("popup-loading", .loading(provider: "Claude")),
            ("popup-slow", .loading(provider: "Google Gemini", isSlow: true)),
            ("popup-short", .result("Write a friendly email to my team about Friday's launch.")),
            ("popup-long", .result(long)),
            ("popup-key", .failed(ProviderError.wrongKey.localizedDescription, fix: .openSettings)),
            ("popup-offline", .failed(ProviderError.noInternet.localizedDescription, fix: .tryAgain)),
            ("popup-moved", .cannotPaste("Write a poem about cats.",
                                         reason: SelectionError.selectionChanged.localizedDescription)),
        ]
        for (name, state) in states { try render(PopupView(state: state, actions: .init()), name: name) }
        try render(EnhanceButtonView {}, name: "button")
        try render(SettingsView(state: .shared, provider: ProviderSettingsModel()), name: "settings")
        let models = (1...20).map { AIModel(id: "maker/model-\($0)", name: "Maker: Model \($0)") }
        try render(ModelList(models: models, selected: "maker/model-2") { _ in }, name: "models")
    }

    private func render<Content: View>(_ view: Content, name: String) throws {
        let hosting = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: hosting.fittingSize),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        let bitmap = try XCTUnwrap(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
        hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
        if let folder = ProcessInfo.processInfo.environment["REFINR_SNAPSHOT"] {
            try bitmap.representation(using: .png, properties: [:])?.write(
                to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png")
            )
        }
    }
}
