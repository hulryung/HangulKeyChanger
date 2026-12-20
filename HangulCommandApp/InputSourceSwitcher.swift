import Carbon
import Cocoa

/// Switches the input source the moment the switch key goes down.
///
/// The macOS "Select the previous input source" shortcut ignores a long press,
/// so in instant mode the key is mapped to F19 instead and this class handles
/// it with a global hotkey. A hotkey needs no Accessibility or Input Monitoring
/// permission, but it only works while the app is running.
@MainActor
final class InputSourceSwitcher {
    static let shared = InputSourceSwitcher()

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var observer: NSObjectProtocol?
    private var lastSourceID: String?
    private var previousSourceID: String?

    private init() {}

    var isRunning: Bool { hotKeyRef != nil }

    func start() {
        guard hotKeyRef == nil else { return }

        lastSourceID = Self.currentSourceID()

        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            MainActor.assumeIsolated { InputSourceSwitcher.shared.toggle() }
            return noErr
        }, 1, &spec, nil, &handlerRef)

        let hotKeyID = EventHotKeyID(signature: OSType(0x48_54_4B_31), id: 1) // "HTK1"
        RegisterEventHotKey(UInt32(kVK_F19), 0, hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)

        // Track changes made elsewhere (menu bar, other shortcuts) so the key
        // always goes back to the source that was in use just before.
        observer = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { InputSourceSwitcher.shared.noteSourceChange() }
        }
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
        if let observer {
            DistributedNotificationCenter.default().removeObserver(observer)
            self.observer = nil
        }
    }

    private func noteSourceChange() {
        let now = Self.currentSourceID()
        if now != lastSourceID {
            previousSourceID = lastSourceID
            lastSourceID = now
        }
    }

    /// Selects the previously used input source, or the next one if there is none yet.
    private func toggle() {
        noteSourceChange()
        let sources = Self.selectableSources()
        let current = Self.currentSourceID()
        let target = sources.first { Self.id(of: $0) == previousSourceID && Self.id(of: $0) != current }
            ?? sources.first { Self.id(of: $0) != current }
        guard let target else { return }
        TISSelectInputSource(target)
        noteSourceChange()
    }

    private static func id(of source: TISInputSource) -> String? {
        guard let pointer = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else { return nil }
        return Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
    }

    private static func currentSourceID() -> String? {
        id(of: TISCopyCurrentKeyboardInputSource().takeRetainedValue())
    }

    private static func selectableSources() -> [TISInputSource] {
        let filter: [CFString: Any] = [
            kTISPropertyInputSourceCategory: kTISCategoryKeyboardInputSource as Any,
            kTISPropertyInputSourceIsSelectCapable: true,
        ]
        return (TISCreateInputSourceList(filter as CFDictionary, false).takeRetainedValue() as? [TISInputSource]) ?? []
    }
}
