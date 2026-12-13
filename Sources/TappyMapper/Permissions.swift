import AppKit
import ApplicationServices
import IOKit.hid

/// Input Monitoring lets us read the Tappy; Accessibility lets us post the remapped keys.
enum Permissions {
    static var inputMonitoring: Bool {
        IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted || CGPreflightListenEventAccess()
    }

    static var accessibility: Bool {
        AXIsProcessTrusted()
    }

    static var allGranted: Bool { inputMonitoring && accessibility }

    /// Adds TappyMapper to the Input Monitoring list and shows macOS's prompt.
    /// IOHIDRequestAccess alone was seen not to register the app, so CoreGraphics' request goes first.
    static func requestInputMonitoring() {
        _ = CGRequestListenEventAccess()
        _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
    }

    static func promptAccessibility() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func openInputMonitoringSettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
    }

    static func openAccessibilitySettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    private static func open(_ url: String) {
        if let u = URL(string: url) { NSWorkspace.shared.open(u) }
    }
}
