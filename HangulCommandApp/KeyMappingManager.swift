import Cocoa
import Combine
import ServiceManagement

// MARK: - Key Info

struct KeyInfo: Equatable {
    let hidUsageCode: UInt32
    let displayName: String

    static let defaultKey = KeyInfo(hidUsageCode: 0xE7, displayName: "Right Command ⌘")

    var fullHIDHex: String {
        String(format: "0x7%08x", hidUsageCode)
    }
}

// MARK: - hidutil Mapping List

struct HIDMapping: Equatable {
    let src: UInt64
    let dst: UInt64
}

/// Pure helpers for reading and merging the hidutil `UserKeyMapping` list,
/// so mappings created by the user or other tools are kept intact.
enum HIDMappingList {
    static let f18: UInt64 = 0x70000006D
    static let f19: UInt64 = 0x70000006E

    /// Destinations this app maps the switch key to: F18 for the macOS
    /// shortcut, F19 for instant mode (see `InputSourceSwitcher`).
    static let ours: Set<UInt64> = [f18, f19]

    static func usage(forKeyCode code: UInt32) -> UInt64 {
        0x700000000 | UInt64(code)
    }

    /// Parses `hidutil property --get UserKeyMapping` output. The list is printed
    /// once per HID service; the result is the union, de-duplicated by source key.
    static func parse(_ output: String) -> [HIDMapping] {
        var result: [HIDMapping] = []
        var seen = Set<UInt64>()
        guard let block = try? NSRegularExpression(pattern: "\\{[^{}]*\\}") else { return [] }
        let range = NSRange(output.startIndex..., in: output)
        for match in block.matches(in: output, range: range) {
            guard let r = Range(match.range, in: output) else { continue }
            let body = String(output[r])
            guard let src = number(after: "HIDKeyboardModifierMappingSrc", in: body),
                  let dst = number(after: "HIDKeyboardModifierMappingDst", in: body),
                  seen.insert(src).inserted else { continue }
            result.append(HIDMapping(src: src, dst: dst))
        }
        return result
    }

    private static func number(after key: String, in body: String) -> UInt64? {
        guard let regex = try? NSRegularExpression(pattern: key + "\"?\\s*[=:]\\s*(0[xX][0-9a-fA-F]+|[0-9]+)"),
              let match = regex.firstMatch(in: body, range: NSRange(body.startIndex..., in: body)),
              let r = Range(match.range(at: 1), in: body) else { return nil }
        let text = String(body[r])
        if text.lowercased().hasPrefix("0x") {
            return UInt64(text.dropFirst(2), radix: 16)
        }
        return UInt64(text)
    }

    static func json(_ mappings: [HIDMapping]) -> String {
        let items = mappings.map {
            String(format: "{\"HIDKeyboardModifierMappingSrc\":0x%llx,\"HIDKeyboardModifierMappingDst\":0x%llx}", $0.src, $0.dst)
        }
        return "{\"UserKeyMapping\":[" + items.joined(separator: ",") + "]}"
    }

    /// Removes this app's entry (`appliedSrc` → F18/F19). If that key had another
    /// mapping before the app replaced it, `displacedDst` puts it back.
    static func removingOurs(from list: [HIDMapping], appliedSrc: UInt64, displacedDst: UInt64?) -> [HIDMapping] {
        var result = list.filter { !($0.src == appliedSrc && ours.contains($0.dst)) }
        if let displacedDst, !result.contains(where: { $0.src == appliedSrc }) {
            result.append(HIDMapping(src: appliedSrc, dst: displacedDst))
        }
        return result
    }

    /// Adds `src` → `dst`, keeping every other entry. Returns the destination of a
    /// mapping that was already set on `src`, if any, so it can be restored later.
    static func addingOurs(to list: [HIDMapping], src: UInt64, dst: UInt64) -> (list: [HIDMapping], displacedDst: UInt64?) {
        let displaced = list.first { $0.src == src && !ours.contains($0.dst) }?.dst
        var result = list.filter { $0.src != src }
        result.append(HIDMapping(src: src, dst: dst))
        return (result, displaced)
    }
}

/// What enabling will change, shown to the user before it happens.
struct EnablePreview {
    let otherMappingCount: Int
    let replacesExistingMapping: Bool
}

// MARK: - Key Code Converter

struct KeyCodeConverter {
    // macOS virtual keycode → HID usage code (USB HID spec)
    private static let virtualToHID: [UInt16: UInt32] = [
        // Modifier keys
        0x36: 0xE7, 0x37: 0xE3,  // Right/Left Command
        0x38: 0xE1, 0x3C: 0xE5,  // Left/Right Shift
        0x3A: 0xE2, 0x3D: 0xE6,  // Left/Right Option
        0x3B: 0xE0, 0x3E: 0xE4,  // Left/Right Control
        0x39: 0x39,               // Caps Lock
        // Letters
        0x00: 0x04, 0x0B: 0x05, 0x08: 0x06, 0x02: 0x07,
        0x0E: 0x08, 0x03: 0x09, 0x05: 0x0A, 0x04: 0x0B,
        0x22: 0x0C, 0x26: 0x0D, 0x28: 0x0E, 0x25: 0x0F,
        0x2E: 0x10, 0x2D: 0x11, 0x1F: 0x12, 0x23: 0x13,
        0x0C: 0x14, 0x0F: 0x15, 0x01: 0x16, 0x11: 0x17,
        0x20: 0x18, 0x09: 0x19, 0x0D: 0x1A, 0x07: 0x1B,
        0x10: 0x1C, 0x06: 0x1D,
        // Numbers
        0x12: 0x1E, 0x13: 0x1F, 0x14: 0x20, 0x15: 0x21,
        0x17: 0x22, 0x16: 0x23, 0x1A: 0x24, 0x1C: 0x25,
        0x19: 0x26, 0x1D: 0x27,
        // Function keys
        0x7A: 0x3A, 0x78: 0x3B, 0x63: 0x3C, 0x76: 0x3D,
        0x60: 0x3E, 0x61: 0x3F, 0x62: 0x40, 0x64: 0x41,
        0x65: 0x42, 0x6D: 0x43, 0x67: 0x44, 0x6F: 0x45,
        // Special
        0x24: 0x28, 0x30: 0x2B, 0x31: 0x2C,
        0x33: 0x2A, 0x35: 0x29, 0x75: 0x4C,
    ]

    private static let keyNames: [UInt16: String] = [
        0x36: "Right Command ⌘", 0x37: "Left Command ⌘",
        0x38: "Left Shift ⇧", 0x3C: "Right Shift ⇧",
        0x3A: "Left Option ⌥", 0x3D: "Right Option ⌥",
        0x3B: "Left Control ⌃", 0x3E: "Right Control ⌃",
        0x39: "Caps Lock ⇪",
        0x00: "A", 0x0B: "B", 0x08: "C", 0x02: "D",
        0x0E: "E", 0x03: "F", 0x05: "G", 0x04: "H",
        0x22: "I", 0x26: "J", 0x28: "K", 0x25: "L",
        0x2E: "M", 0x2D: "N", 0x1F: "O", 0x23: "P",
        0x0C: "Q", 0x0F: "R", 0x01: "S", 0x11: "T",
        0x20: "U", 0x09: "V", 0x0D: "W", 0x07: "X",
        0x10: "Y", 0x06: "Z",
        0x12: "1", 0x13: "2", 0x14: "3", 0x15: "4",
        0x17: "5", 0x16: "6", 0x1A: "7", 0x1C: "8",
        0x19: "9", 0x1D: "0",
        0x7A: "F1", 0x78: "F2", 0x63: "F3", 0x76: "F4",
        0x60: "F5", 0x61: "F6", 0x62: "F7", 0x64: "F8",
        0x65: "F9", 0x6D: "F10", 0x67: "F11", 0x6F: "F12",
        0x24: "Return ↩", 0x30: "Tab ⇥", 0x31: "Space",
        0x33: "Delete ⌫", 0x35: "Escape ⎋", 0x75: "Forward Delete ⌦",
    ]

    static func convert(virtualKeyCode: UInt16) -> KeyInfo? {
        guard let hid = virtualToHID[virtualKeyCode],
              let name = keyNames[virtualKeyCode] else { return nil }
        return KeyInfo(hidUsageCode: hid, displayName: name)
    }

    static func extractKeyInfo(from event: NSEvent) -> KeyInfo? {
        let keyCode = event.keyCode
        if event.type == .flagsChanged {
            let isDown: Bool
            switch keyCode {
            case 0x36, 0x37: isDown = event.modifierFlags.contains(.command)
            case 0x38, 0x3C: isDown = event.modifierFlags.contains(.shift)
            case 0x3A, 0x3D: isDown = event.modifierFlags.contains(.option)
            case 0x3B, 0x3E: isDown = event.modifierFlags.contains(.control)
            case 0x39: isDown = event.modifierFlags.contains(.capsLock)
            default: isDown = true
            }
            return isDown ? convert(virtualKeyCode: keyCode) : nil
        } else if event.type == .keyDown {
            return convert(virtualKeyCode: keyCode)
        }
        return nil
    }
}

// MARK: - Key Mapping Manager

@MainActor
class KeyMappingManager: ObservableObject {
    static let shared = KeyMappingManager()

    @Published var isMappingEnabled = false
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var sourceKeyInfo: KeyInfo
    @Published var capturedKeyInfo: KeyInfo?
    /// Instant mode: the app stays running and switches on key down, so a long
    /// press works too. Off by default; the macOS shortcut handles the key then.
    @Published private(set) var isInstantSwitchEnabled: Bool

    private var keyMonitor: Any?
    private var mappingsBeforeCapture: [HIDMapping]?

    private enum DefaultsKey {
        static let appliedSrc = "appliedHIDSrc"
        static let displacedDst = "displacedHIDDst"
        static let displacedBootTime = "displacedBootTime"
        static let savedHotkey = "savedInputSourceHotkey"
        static let instantSwitch = "instantSwitchEnabled"
    }

    private init() {
        sourceKeyInfo = Self.loadSourceKey()
        isInstantSwitchEnabled = UserDefaults.standard.bool(forKey: DefaultsKey.instantSwitch)
        cleanupLegacyLaunchAgent()
        Task { await checkCurrentStatus() }
    }

    // MARK: - Source Key Persistence

    nonisolated private static func loadSourceKey() -> KeyInfo {
        guard let hid = UserDefaults.standard.object(forKey: "sourceHIDUsageCode") as? Int,
              let name = UserDefaults.standard.string(forKey: "sourceKeyDisplayName") else {
            return .defaultKey
        }
        return KeyInfo(hidUsageCode: UInt32(hid), displayName: name)
    }

    func setSourceKey(_ keyInfo: KeyInfo) {
        sourceKeyInfo = keyInfo
        UserDefaults.standard.set(Int(keyInfo.hidUsageCode), forKey: "sourceHIDUsageCode")
        UserDefaults.standard.set(keyInfo.displayName, forKey: "sourceKeyDisplayName")

        if isMappingEnabled {
            Task { _ = await enableMapping() }
        }
    }

    // MARK: - Key Capture

    func startKeyCapture() {
        capturedKeyInfo = nil

        // Temporarily clear hidutil mapping so we detect physical keys.
        // The current list is put back in stopKeyCapture().
        if mappingsBeforeCapture == nil {
            mappingsBeforeCapture = readCurrentMappings()
        }
        writeMappings([])

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            if let keyInfo = KeyCodeConverter.extractKeyInfo(from: event) {
                Task { @MainActor [weak self] in
                    guard let self, self.capturedKeyInfo == nil else { return }
                    self.capturedKeyInfo = keyInfo
                    if let monitor = self.keyMonitor {
                        NSEvent.removeMonitor(monitor)
                        self.keyMonitor = nil
                    }
                }
            }
            return nil
        }
    }

    func stopKeyCapture() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }

        // Put back the mappings that were active before capture
        if let saved = mappingsBeforeCapture {
            mappingsBeforeCapture = nil
            writeMappings(saved)
        }
        if isMappingEnabled {
            applyHidutil()
        }
    }

    // MARK: - Mapping Operations

    private var sourceUsage: UInt64 {
        HIDMappingList.usage(forKeyCode: sourceKeyInfo.hidUsageCode)
    }

    private var targetUsage: UInt64 {
        isInstantSwitchEnabled ? HIDMappingList.f19 : HIDMappingList.f18
    }

    /// True when the app has to stay running for the switch key to work.
    var needsToStayRunning: Bool {
        isInstantSwitchEnabled && UserDefaults.standard.bool(forKey: "mappingEnabled")
    }

    func setInstantSwitch(_ enabled: Bool) {
        isInstantSwitchEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: DefaultsKey.instantSwitch)
        if UserDefaults.standard.bool(forKey: "mappingEnabled") {
            applyHidutil()
        }
    }

    /// Never install an F19 mapping without a working handler. This also
    /// covers upgrades from 2.6.0, which didn't need event posting access.
    private func prepareInstantSwitch() {
        let switcher = InputSourceSwitcher.shared
        guard isInstantSwitchEnabled else {
            switcher.stop()
            return
        }
        let ready = switcher.start { [weak self] in
            self?.setInstantSwitch(false)
            self?.errorMessage = LanguageManager.shared.localized("instant.unavailable")
        }
        if !ready {
            switcher.stop()
            isInstantSwitchEnabled = false
            UserDefaults.standard.set(false, forKey: DefaultsKey.instantSwitch)
            errorMessage = LanguageManager.shared.localized("instant.unavailable")
        }
    }

    /// The source key this app last mapped. Versions before 2.5.0 did not record it.
    private var appliedUsage: UInt64 {
        (UserDefaults.standard.object(forKey: DefaultsKey.appliedSrc) as? NSNumber)?.uint64Value ?? sourceUsage
    }

    /// hidutil mappings do not survive a restart, so a replaced mapping is only
    /// worth restoring within the boot session in which it was recorded.
    private var displacedDst: UInt64? {
        let defaults = UserDefaults.standard
        guard let dst = (defaults.object(forKey: DefaultsKey.displacedDst) as? NSNumber)?.uint64Value,
              defaults.double(forKey: DefaultsKey.displacedBootTime) == Self.bootTime else { return nil }
        return dst
    }

    private static let bootTime: Double = {
        var tv = timeval()
        var size = MemoryLayout<timeval>.size
        var mib: [Int32] = [CTL_KERN, KERN_BOOTTIME]
        guard sysctl(&mib, 2, &tv, &size, nil, 0) == 0 else { return 0 }
        return Double(tv.tv_sec)
    }()

    private func readCurrentMappings() -> [HIDMapping] {
        guard let data = try? executeProcess("/usr/bin/hidutil", arguments: ["property", "--get", "UserKeyMapping"]),
              let output = String(data: data, encoding: .utf8) else { return [] }
        return HIDMappingList.parse(output)
    }

    private func writeMappings(_ mappings: [HIDMapping]) {
        _ = try? executeProcess("/usr/bin/hidutil", arguments: ["property", "--set", HIDMappingList.json(mappings)])
    }

    /// The current list without this app's entry, with any mapping it replaced put back.
    private func mappingsWithoutOurs() -> [HIDMapping] {
        HIDMappingList.removingOurs(from: readCurrentMappings(), appliedSrc: appliedUsage, displacedDst: displacedDst)
    }

    /// Adds this app's mapping to the existing list instead of replacing the list.
    func applyHidutil() {
        prepareInstantSwitch()
        let merged = HIDMappingList.addingOurs(to: mappingsWithoutOurs(), src: sourceUsage, dst: targetUsage)
        writeMappings(merged.list)

        let defaults = UserDefaults.standard
        defaults.set(NSNumber(value: sourceUsage), forKey: DefaultsKey.appliedSrc)
        if let displaced = merged.displacedDst {
            defaults.set(NSNumber(value: displaced), forKey: DefaultsKey.displacedDst)
            defaults.set(Self.bootTime, forKey: DefaultsKey.displacedBootTime)
        } else {
            defaults.removeObject(forKey: DefaultsKey.displacedDst)
            defaults.removeObject(forKey: DefaultsKey.displacedBootTime)
        }
    }

    /// Removes only this app's mapping and leaves the rest of the list alone.
    private func removeHidutil() {
        writeMappings(mappingsWithoutOurs())
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: DefaultsKey.appliedSrc)
        defaults.removeObject(forKey: DefaultsKey.displacedDst)
        defaults.removeObject(forKey: DefaultsKey.displacedBootTime)
    }

    /// Describes what enabling will change, without changing anything.
    func enablePreview() -> EnablePreview {
        let base = mappingsWithoutOurs()
        return EnablePreview(
            otherMappingCount: base.filter { $0.src != sourceUsage }.count,
            replacesExistingMapping: base.contains { $0.src == sourceUsage }
        )
    }

    func checkCurrentStatus() async {
        isLoading = true
        errorMessage = nil

        let savedEnabled = UserDefaults.standard.bool(forKey: "mappingEnabled")

        let hidutilActive = readCurrentMappings().contains {
            $0.src == sourceUsage && $0.dst == targetUsage
        }

        isMappingEnabled = savedEnabled && hidutilActive
        isLoading = false
    }

    func enableMapping() async -> Bool {
        isLoading = true
        errorMessage = nil

        // Apply hidutil immediately
        applyHidutil()

        // Set F18 as input source shortcut
        setF18AsInputSourceShortcut()

        // Save state
        UserDefaults.standard.set(true, forKey: "mappingEnabled")

        // Register as login item. The mapping already works at this point, so a
        // failure here only means it is not re-applied at the next login.
        var loginItemError: String?
        do {
            try SMAppService.mainApp.register()
        } catch {
            loginItemError = String(format: LanguageManager.shared.localized("error.loginItem"), error.localizedDescription)
        }

        let warning = errorMessage ?? loginItemError
        await checkCurrentStatus()
        errorMessage = warning
        return isMappingEnabled
    }

    func disableMapping() async -> Bool {
        isLoading = true
        errorMessage = nil

        // Remove only our hidutil mapping
        removeHidutil()

        // Restore the input source shortcut that was set before enabling
        restoreInputSourceShortcut()

        // Unregister login item
        try? await SMAppService.mainApp.unregister()

        // Clear state
        UserDefaults.standard.set(false, forKey: "mappingEnabled")
        InputSourceSwitcher.shared.stop()

        isMappingEnabled = false
        isLoading = false
        return true
    }

    // MARK: - Input Source Shortcut

    private static let f18HotkeyParameters = [65535, 79, 8388608]

    /// Symbolic hotkey 60 is "Select the previous input source".
    private func currentInputSourceHotkey() -> [String: Any]? {
        UserDefaults(suiteName: "com.apple.symbolichotkeys")?
            .dictionary(forKey: "AppleSymbolicHotKeys")?["60"] as? [String: Any]
    }

    private func isF18Hotkey(_ hotkey: [String: Any]) -> Bool {
        let parameters = (hotkey["value"] as? [String: Any])?["parameters"] as? [NSNumber]
        return parameters?.map(\.intValue) == Self.f18HotkeyParameters
    }

    /// Remembers the user's shortcut so disabling can put it back.
    private func saveInputSourceShortcutIfNeeded() {
        guard let hotkey = currentInputSourceHotkey(), !isF18Hotkey(hotkey),
              let data = try? PropertyListSerialization.data(fromPropertyList: hotkey, format: .xml, options: 0) else { return }
        UserDefaults.standard.set(data, forKey: DefaultsKey.savedHotkey)
    }

    private func setF18AsInputSourceShortcut() {
        saveInputSourceShortcutIfNeeded()
        _ = try? executeProcess("/usr/bin/defaults", arguments: [
            "write", "com.apple.symbolichotkeys",
            "AppleSymbolicHotKeys", "-dict-add", "60",
            "<dict><key>enabled</key><true/><key>value</key><dict><key>parameters</key><array><integer>65535</integer><integer>79</integer><integer>8388608</integer></array><key>type</key><string>standard</string></dict></dict>"
        ])
        _ = try? executeProcess(
            "/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings",
            arguments: ["-u"]
        )
    }

    /// Restores the shortcut saved when enabling, or Control+Space (the macOS
    /// default) if there was nothing to save.
    private func restoreInputSourceShortcut() {
        var fragment = "<dict><key>enabled</key><true/><key>value</key><dict><key>parameters</key><array><integer>32</integer><integer>49</integer><integer>262144</integer></array><key>type</key><string>standard</string></dict></dict>"
        if let data = UserDefaults.standard.data(forKey: DefaultsKey.savedHotkey),
           let xml = String(data: data, encoding: .utf8),
           let start = xml.range(of: "<dict>"),
           let end = xml.range(of: "</dict>", options: .backwards) {
            fragment = String(xml[start.lowerBound..<end.upperBound])
        }
        UserDefaults.standard.removeObject(forKey: DefaultsKey.savedHotkey)
        _ = try? executeProcess("/usr/bin/defaults", arguments: [
            "write", "com.apple.symbolichotkeys",
            "AppleSymbolicHotKeys", "-dict-add", "60",
            fragment
        ])
        _ = try? executeProcess(
            "/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings",
            arguments: ["-u"]
        )
    }

    // MARK: - Legacy Cleanup

    /// Remove old LaunchAgent files from previous versions
    private nonisolated func cleanupLegacyLaunchAgent() {
        let plistPath = "/Library/LaunchAgents/com.hangulcommand.userkeymapping.plist"
        let scriptPath = "/Users/Shared/bin/hangulkeymapping"
        if FileManager.default.fileExists(atPath: plistPath) || FileManager.default.fileExists(atPath: scriptPath) {
            let script = """
            do shell script "
                launchctl remove 'com.hangulcommand.userkeymapping' 2>/dev/null || true;
                rm -f '\(plistPath)' 2>/dev/null || true;
                rm -f '\(scriptPath)' 2>/dev/null || true;
            " with administrator privileges
            """
            DispatchQueue.global(qos: .utility).async {
                let appleScript = NSAppleScript(source: script)
                var errorDict: NSDictionary?
                appleScript?.executeAndReturnError(&errorDict)
            }
        }
    }

    // MARK: - Helpers

    func executeProcess(_ launchPath: String, arguments: [String]) throws -> Data {
        let process = Process()
        let pipe = Pipe()
        let errorPipe = Pipe()

        defer {
            if process.isRunning { process.terminate() }
            pipe.fileHandleForReading.closeFile()
            errorPipe.fileHandleForReading.closeFile()
        }

        process.launchPath = launchPath
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = errorPipe

        do {
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus != 0 {
                _ = errorPipe.fileHandleForReading.readDataToEndOfFile()
                throw NSError(domain: "KeyMapping", code: Int(process.terminationStatus))
            }
            return pipe.fileHandleForReading.readDataToEndOfFile()
        } catch {
            throw error
        }
    }
}
