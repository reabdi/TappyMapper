import AppKit
import SwiftUI

@main
enum Entry {
    static func main() {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count {
            MainActor.assumeIsolated { Snapshot.run(outputDir: args[i + 1]) }
            return
        }
        TappyMapperApp.main()
    }
}

/// Owns the app state so shutdown always reaches it, independent of any view appearing.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let state = AppState()

    func applicationWillTerminate(_ notification: Notification) {
        // Release held keys and give the Tappy back to macOS so it works as usual after quitting.
        state.shutdown()
    }
}

struct TappyMapperApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    private var state: AppState { delegate.state }

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent(state: state)
        } label: {
            MenuBarIcon(state: state)
        }
        .menuBarExtraStyle(.window)

        Window("TappyMapper", id: "settings") {
            SettingsView(state: state)
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 760, height: 560)
    }
}

private struct MenuBarIcon: View {
    @ObservedObject var state: AppState

    var body: some View {
        Image(systemName: state.isRemapping ? "hand.tap.fill" : "hand.tap")
    }
}

private struct MenuBarContent: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        MenuBarView(state: state) {
            dismiss()
            openWindow(id: "settings")
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
