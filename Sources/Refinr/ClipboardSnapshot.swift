import AppKit

/// A copy of everything on the clipboard: text, formatting, images and files.
struct ClipboardSnapshot {
    private let items: [[NSPasteboard.PasteboardType: Data]]

    init(_ pasteboard: NSPasteboard) {
        items = (pasteboard.pasteboardItems ?? []).map { item in
            var contents: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types { contents[type] = item.data(forType: type) }
            return contents
        }
    }

    /// Does nothing if the clipboard has changed since, so a newer copy is never overwritten.
    func restore(to pasteboard: NSPasteboard, ifChangeCountIs expected: Int) {
        guard pasteboard.changeCount == expected else { return }
        pasteboard.clearContents()
        let restored = items.filter { !$0.isEmpty }.map { contents in
            let item = NSPasteboardItem()
            for (type, data) in contents { item.setData(data, forType: type) }
            return item
        }
        if !restored.isEmpty { pasteboard.writeObjects(restored) }
    }

    /// Writes text marked so clipboard managers skip it. Returns the new change count.
    static func writeTemporary(_ text: String, to pasteboard: NSPasteboard) -> Int {
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        for marker in ["org.nspasteboard.TransientType", "org.nspasteboard.ConcealedType"] {
            item.setData(Data(), forType: NSPasteboard.PasteboardType(marker))
        }
        pasteboard.clearContents()
        pasteboard.writeObjects([item])
        return pasteboard.changeCount
    }
}
