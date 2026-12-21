import Carbon
import Cocoa

/// Turn each physical F19 press into one tap of the system's F18 shortcut.
/// Selecting a source via TIS from a background app can leave the foreground
/// IME out of sync, splitting compound Hangul in clients such as WebKit.
@MainActor
final class InputSourceSwitcher {
    static let shared = InputSourceSwitcher()

    private nonisolated static let hotKeyID = EventHotKeyID(signature: 0x48_54_4B_31, id: 1) // HTK1
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var isDown = false
    private var onFailure: (() -> Void)?

    private init() {}

    func start(onFailure: @escaping () -> Void) -> Bool {
        guard CGPreflightPostEventAccess() else { return false }
        guard hotKeyRef == nil else { return true }

        var specs = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var key = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                    EventParamType(typeEventHotKeyID), nil,
                                    MemoryLayout<EventHotKeyID>.size, nil, &key) == noErr,
                  key.signature == InputSourceSwitcher.hotKeyID.signature, key.id == InputSourceSwitcher.hotKeyID.id else {
                return OSStatus(eventNotHandledErr)
            }
            let pressed = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            MainActor.assumeIsolated { InputSourceSwitcher.shared.handle(pressed: pressed) }
            return noErr
        }, specs.count, &specs, nil, &handlerRef)
        guard status == noErr else { return false }

        guard RegisterEventHotKey(UInt32(kVK_F19), 0, Self.hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef) == noErr else {
            stop()
            return false
        }
        self.onFailure = onFailure
        return true
    }

    func stop() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let handlerRef {
            RemoveEventHandler(handlerRef)
            self.handlerRef = nil
        }
        isDown = false
        onFailure = nil
    }

    private func handle(pressed: Bool) {
        guard isDown != pressed else { return }
        isDown = pressed
        guard pressed else { return }

        guard CGPreflightPostEventAccess(),
              let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_F18), keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_F18), keyDown: false) else {
            onFailure?()
            return
        }
        // Match symbolic hotkey 60 without inheriting any held modifiers.
        down.flags = .maskSecondaryFn
        up.flags = .maskSecondaryFn
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }
}
