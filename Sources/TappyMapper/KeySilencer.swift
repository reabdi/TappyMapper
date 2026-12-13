import CoreGraphics
import Foundation
import TappyCore

/// Stops the Tappy's own key presses from reaching apps (see `Silencer` for why it works this way):
/// remaps the Tappy's codes to spare keys with `hidutil`, for the Tappy only, and drops those
/// spare keys with an event tap. `deactivate()` undoes both, so the Tappy goes back to how it came.
@MainActor
final class KeySilencer {
    /// Marks events TappyMapper posts itself, so the tap never drops them.
    nonisolated static let ownEventMarker: Int64 = 0x7461_7070_79 // "tappy"

    private var tap: CFMachPort?
    private var tapSource: CFRunLoopSource?
    private var applied: [Silencer.Assignment]?

    var isActive: Bool { tap != nil && applied != nil }

    /// Installs the tap if needed and makes the Tappy's remap match `known`. Returns whether both are in place.
    @discardableResult
    func activate(known: [ButtonID]) -> Bool {
        if tap == nil { installTap() }
        guard tap != nil else { return false }
        let wanted = Silencer.assignments(known: known)
        if wanted != applied {
            applied = Self.runHidutil(Silencer.userKeyMappingJSON(wanted)) ? wanted : nil
        }
        return isActive
    }

    /// Re-sends the remap even if it looks unchanged (the Tappy reconnected and macOS forgot it).
    @discardableResult
    func reapply(known: [ButtonID]) -> Bool {
        applied = nil
        return activate(known: known)
    }

    /// Clears the Tappy's remap first, then removes the tap, so no spare key ever gets through.
    func deactivate() {
        _ = Self.runHidutil(Silencer.userKeyMappingJSON([]))
        applied = nil
        if let tapSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), tapSource, .commonModes) }
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        tap = nil
        tapSource = nil
    }

    private func installTap() {
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue) | CGEventMask(1 << CGEventType.keyUp.rawValue)
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, ctx in
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    let me = Unmanaged<KeySilencer>.fromOpaque(ctx!).takeUnretainedValue()
                    if let tap = MainActor.assumeIsolated({ me.tap }) { CGEvent.tapEnable(tap: tap, enable: true) }
                    return Unmanaged.passUnretained(event)
                }
                return KeySilencer.shouldDrop(event) ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: ctx
        ) else { return }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        tap = port
        tapSource = source
    }

    nonisolated private static func shouldDrop(_ event: CGEvent) -> Bool {
        if event.getIntegerValueField(.eventSourceUserData) == ownEventMarker { return false }
        let code = UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))
        return Silencer.spareMacKeyCodes.contains(code)
    }

    private static func runHidutil(_ json: String) -> Bool {
        let matching = #"{"VendorID":\#(HIDController.vendorID),"ProductID":\#(HIDController.productID)}"#
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/hidutil")
        p.arguments = ["property", "--matching", matching, "--set", json]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do {
            try p.run()
            p.waitUntilExit()
            return p.terminationStatus == 0
        } catch {
            return false
        }
    }
}
