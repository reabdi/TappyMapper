import Foundation
import IOKit.hid
import TappyCore

enum DeviceStatus: Equatable {
    case notFound
    case connected(seized: Bool)
    case permissionMissing(String)
}

/// Finds the BOOX Tappy (and only it), reads its button inputs over a shared connection, and keeps
/// its own key presses from reaching apps (`KeySilencer`). If permissions are missing or that fails,
/// the Tappy is left alone and keeps working normally.
@MainActor
final class HIDController {
    static let vendorID = 0x2B54
    static let productID = 0x1600

    /// The decoded input plus the modifier keys the Tappy holds at that moment.
    var onInput: (DecodedInput, ModifierSet) -> Void = { _, _ in }
    var onStatus: (DeviceStatus) -> Void = { _ in }

    private var manager: IOHIDManager?
    /// Every matched Tappy HID device (one per HID interface), and the ones we have open.
    private var matched: [IOHIDDevice] = []
    private var opened: [IOHIDDevice] = []
    private let silencer = KeySilencer()
    /// The buttons the user has detected; their codes get silenced too.
    private var known: [ButtonID] = []
    private var permissionMissing: String?
    private var decoder = ButtonDecoder()

    func start() {
        guard manager == nil else { return }
        let m = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatching(m, [
            kIOHIDVendorIDKey: Self.vendorID,
            kIOHIDProductIDKey: Self.productID,
        ] as CFDictionary)

        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(m, { ctx, _, _, device in
            let me = Unmanaged<HIDController>.fromOpaque(ctx!).takeUnretainedValue()
            MainActor.assumeIsolated { me.deviceAdded(device) }
        }, ctx)
        IOHIDManagerRegisterDeviceRemovalCallback(m, { ctx, _, _, device in
            let me = Unmanaged<HIDController>.fromOpaque(ctx!).takeUnretainedValue()
            MainActor.assumeIsolated { me.deviceRemoved(device) }
        }, ctx)
        // The manager itself is never opened: matching callbacks still fire once it's scheduled,
        // and each device is opened only after the permission check in deviceAdded.
        IOHIDManagerScheduleWithRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        manager = m
        publishStatus()
    }

    // Callback contexts hold this object unretained: it must outlive the manager. stop() in deinit guarantees it.
    deinit {
        MainActor.assumeIsolated { stop() }
    }

    func stop() {
        silencer.deactivate()
        for device in opened {
            IOHIDDeviceRegisterInputValueCallback(device, nil, nil)
            IOHIDDeviceUnscheduleFromRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
            IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        opened.removeAll()
        matched.removeAll()
        decoder = ButtonDecoder()
        if let m = manager {
            IOHIDManagerUnscheduleFromRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
            IOHIDManagerClose(m, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        manager = nil
    }

    /// Re-check permissions and try again (e.g. after the user grants them).
    func restart() {
        stop()
        start()
    }

    private func deviceAdded(_ device: IOHIDDevice) {
        guard !matched.contains(where: { $0 === device }) else { return }
        matched.append(device)
        guard Permissions.allGranted else {
            permissionMissing = [
                Permissions.inputMonitoring ? nil : "Input Monitoring",
                Permissions.accessibility ? nil : "Accessibility",
            ].compactMap { $0 }.joined(separator: " and ")
            publishStatus()
            return
        }
        permissionMissing = nil
        // Exclusive (Seize) opens of keyboard-type devices need root on current macOS, so open shared.
        if IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess {
            opened.append(device)
            let ctx = Unmanaged.passUnretained(self).toOpaque()
            IOHIDDeviceRegisterInputValueCallback(device, { ctx, _, _, value in
                let me = Unmanaged<HIDController>.fromOpaque(ctx!).takeUnretainedValue()
                MainActor.assumeIsolated { me.handle(value) }
            }, ctx)
            IOHIDDeviceScheduleWithRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        }
        // A reconnected Tappy is a new HID service that doesn't have the remap yet. Its event
        // service can appear a moment after the device, so send the remap again shortly after.
        silencer.reapply(known: known)
        publishStatus()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self, !self.matched.isEmpty, self.permissionMissing == nil else { return }
            self.silencer.reapply(known: self.known)
            self.publishStatus()
        }
    }

    /// Call when the detected buttons change, so newly detected codes get silenced too.
    func setKnownButtons(_ buttons: [ButtonID]) {
        guard buttons != known else { return }
        known = buttons
        guard !opened.isEmpty else { return }
        silencer.activate(known: known)
        publishStatus()
    }

    private func deviceRemoved(_ device: IOHIDDevice) {
        matched.removeAll { $0 === device }
        opened.removeAll { $0 === device }
        if matched.isEmpty {
            decoder = ButtonDecoder()
            silencer.deactivate()
        }
        publishStatus()
    }

    /// Remapping only if every matched interface is being read and the Tappy's own keys are silenced.
    private func publishStatus() {
        if matched.isEmpty {
            onStatus(.notFound)
        } else if let missing = permissionMissing {
            onStatus(.permissionMissing(missing))
        } else {
            onStatus(.connected(seized: opened.count == matched.count && silencer.isActive))
        }
    }

    private func handle(_ value: IOHIDValue) {
        let element = IOHIDValueGetElement(value)
        let input = decoder.decode(
            usagePage: IOHIDElementGetUsagePage(element),
            usage: IOHIDElementGetUsage(element),
            value: IOHIDValueGetIntegerValue(value)
        )
        if input != .ignored { onInput(input, decoder.modifiers) }
    }
}
