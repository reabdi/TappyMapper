import AppKit
import CoreGraphics
import TappyCore

/// Posts the events for a mapped action. Called once on press (down: true) and once on release.
enum EventOutput {
    static func perform(_ action: Action, for button: ButtonID, down: Bool) {
        switch action {
        case .none:
            return
        case .keyCombo(let combo):
            postKey(combo, down: down)
        case .media(let key):
            postMedia(key, down: down)
        case .original:
            if let media = MediaKey.original(for: button) {
                postMedia(media, down: down)
            } else if button.usagePage == 0x07, let code = HIDKeyTable.macKeyCode(forKeyboardUsage: button.usage) {
                postKey(KeyCombo(keyCode: code), down: down)
            }
        }
    }

    private static func postKey(_ combo: KeyCombo, down: Bool) {
        let source = CGEventSource(stateID: .hidSystemState)
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: combo.keyCode, keyDown: down) else { return }
        var flags: CGEventFlags = []
        if combo.modifiers.contains(.command) { flags.insert(.maskCommand) }
        if combo.modifiers.contains(.option) { flags.insert(.maskAlternate) }
        if combo.modifiers.contains(.control) { flags.insert(.maskControl) }
        if combo.modifiers.contains(.shift) { flags.insert(.maskShift) }
        event.flags = flags
        event.setIntegerValueField(.eventSourceUserData, value: KeySilencer.ownEventMarker)
        event.post(tap: .cghidEventTap)
    }

    private static func nxKeyType(_ key: MediaKey) -> Int {
        switch key {
        case .volumeUp: return 0        // NX_KEYTYPE_SOUND_UP
        case .volumeDown: return 1      // NX_KEYTYPE_SOUND_DOWN
        case .brightnessUp: return 2    // NX_KEYTYPE_BRIGHTNESS_UP
        case .brightnessDown: return 3  // NX_KEYTYPE_BRIGHTNESS_DOWN
        case .mute: return 7            // NX_KEYTYPE_MUTE
        case .playPause: return 16      // NX_KEYTYPE_PLAY
        case .next: return 17           // NX_KEYTYPE_NEXT
        case .previous: return 18       // NX_KEYTYPE_PREVIOUS
        }
    }

    private static func postMedia(_ key: MediaKey, down: Bool) {
        let type = nxKeyType(key)
        let data1 = (type << 16) | ((down ? 0xA : 0xB) << 8)
        let event = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: NSEvent.ModifierFlags(rawValue: down ? 0xA00 : 0xB00),
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: 0,
            context: nil,
            subtype: 8,
            data1: data1,
            data2: -1
        )
        event?.cgEvent?.post(tap: .cghidEventTap)
    }
}
