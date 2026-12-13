import AppKit
import SwiftUI
import TappyCore

/// `TappyMapper --snapshot <dir>` renders each screen with demo data to PNGs (light and dark),
/// so the UI can be checked without the Tappy or any permissions.
@MainActor
enum Snapshot {
    static func run(outputDir: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let dir = URL(fileURLWithPath: outputDir)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let shots: [(String, CGSize, () -> AnyView)] = [
            ("settings-buttons", CGSize(width: 760, height: 560), {
                AnyView(SettingsView(state: .demo(), selection: .buttons))
            }),
            ("settings-app-rule", CGSize(width: 760, height: 560), {
                AnyView(SettingsView(state: .demo(), selection: .app("com.apple.Preview")))
            }),
            ("settings-permissions", CGSize(width: 760, height: 620), {
                AnyView(SettingsView(state: .demo(status: .permissionMissing("Input Monitoring and Accessibility"), permissions: false), selection: .buttons))
            }),
            ("settings-empty", CGSize(width: 760, height: 560), {
                AnyView(SettingsView(state: .demo(status: .notFound, buttons: false), selection: .buttons))
            }),
            ("detect-waiting", CGSize(width: 400, height: 260), {
                let s = AppState.demo(); s.detecting = true
                return AnyView(DetectSheet(state: s).background(.windowBackground))
            }),
            ("detect-touch", CGSize(width: 400, height: 300), {
                let s = AppState.demo(); s.detecting = true; s.touchOnlyWarning = true
                return AnyView(DetectSheet(state: s).background(.windowBackground))
            }),
            ("detect-label", CGSize(width: 400, height: 320), {
                let s = AppState.demo(); s.pendingLabelFor = ButtonID(0x0C, 0xE9)
                return AnyView(DetectSheet(state: s).background(.windowBackground))
            }),
            ("menubar", CGSize(width: 300, height: 260), {
                AnyView(MenuBarView(state: .demo(), openSettings: {}).background(.windowBackground))
            }),
            ("menubar-permissions", CGSize(width: 300, height: 300), {
                AnyView(MenuBarView(state: .demo(status: .permissionMissing("Accessibility"), permissions: false), openSettings: {}).background(.windowBackground))
            }),
        ]

        for (name, size, make) in shots {
            for dark in [false, true] {
                let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
                let window = NSWindow(
                    contentRect: CGRect(origin: .zero, size: size),
                    styleMask: [.titled, .closable, .fullSizeContentView],
                    backing: .buffered, defer: false
                )
                window.appearance = appearance
                window.title = "TappyMapper"
                window.contentView = NSHostingView(rootView: make())
                window.setFrameOrigin(CGPoint(x: -10000, y: -10000))
                window.orderFrontRegardless()
                RunLoop.main.run(until: Date().addingTimeInterval(0.8))
                // Capture the whole window frame (title bar + toolbar) when possible.
                let view = window.contentView!.superview ?? window.contentView!
                guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
                view.cacheDisplay(in: view.bounds, to: rep)
                let file = dir.appendingPathComponent("\(name)-\(dark ? "dark" : "light").png")
                try? rep.representation(using: .png, properties: [:])?.write(to: file)
                window.orderOut(nil)
                print("wrote", file.path)
            }
        }
    }
}
