import Carbon.HIToolbox

/// A system-wide shortcut. While registered, the app in front doesn't receive these keys.
@MainActor
final class HotKey {
    var action: (() -> Void)?
    private let keyCode: Int
    private let modifiers: Int
    private let id: UInt32
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?

    /// `id` must be different for every shortcut in the app.
    init(id: UInt32, keyCode: Int, modifiers: Int = 0) {
        self.id = id
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// Returns false if the shortcut couldn't be registered.
    @discardableResult
    func register() -> Bool {
        if hotKeyRef != nil { return true }
        guard installHandler() else { return false }
        let hotKeyID = EventHotKeyID(signature: 0x5246_4E52, id: id) // "RFNR"
        let status = RegisterEventHotKey(
            UInt32(keyCode), UInt32(modifiers), hotKeyID,
            GetApplicationEventTarget(), 0, &hotKeyRef
        )
        return status == noErr
    }

    func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        hotKeyRef = nil
    }

    private func installHandler() -> Bool {
        if handlerRef != nil { return true }
        var type = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)
        )
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            var pressed = EventHotKeyID()
            GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &pressed
            )
            let hotKey = Unmanaged<HotKey>.fromOpaque(context).takeUnretainedValue()
            // Carbon delivers application events on the main thread.
            return MainActor.assumeIsolated {
                // Every handler sees every shortcut, so pass on the ones that aren't ours.
                guard hotKey.id == pressed.id else { return OSStatus(eventNotHandledErr) }
                hotKey.action?()
                return noErr
            }
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handlerRef)
        return status == noErr
    }
}
