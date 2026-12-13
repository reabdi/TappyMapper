import AppKit
import SwiftUI
import TappyCore

/// Chooses what a button does: original input, nothing, a recorded shortcut, or a media key.
/// For an app rule (`app != nil`) it also offers "Use Default".
struct ActionPicker: View {
    @ObservedObject var state: AppState
    let button: ButtonID
    let app: String?

    private var target: RecordingTarget { RecordingTarget(button: button, app: app) }
    /// Only one recorder at a time: starting another one cancels this one.
    private var recording: Bool { state.recordingTarget == target }

    var body: some View {
        if recording {
            ShortcutRecorder(
                onCapture: { combo in
                    state.setAction(.keyCombo(combo), for: button, app: app)
                    state.recordingTarget = nil
                },
                onCancel: { state.recordingTarget = nil }
            )
        } else {
            menu
        }
    }

    private var explicit: Action? { state.explicitAction(for: button, app: app) }

    private var menu: some View {
        Menu {
            if let app {
                Button {
                    state.setAction(nil, for: button, app: app)
                } label: {
                    checkmarked("Use Default (\(state.effectiveAction(for: button, app: nil).summary(for: button)))", explicit == nil)
                }
                Divider()
            }
            Button {
                state.setAction(app == nil ? nil : .original, for: button, app: app)
            } label: {
                checkmarked("Original (\(button.displayName))", app == nil ? (explicit ?? .original) == .original : explicit == .original)
            }
            Button {
                state.setAction(Action.none, for: button, app: app)
            } label: {
                checkmarked("Do Nothing", explicit == Action.none)
            }
            Divider()
            Button("Record Shortcut…") { state.recordingTarget = target }
            Menu("Media Key") {
                ForEach(MediaKey.allCases, id: \.self) { key in
                    Button {
                        state.setAction(.media(key), for: button, app: app)
                    } label: {
                        Label(key.title, systemImage: key.symbolName)
                    }
                }
            }
        } label: {
            currentLabel
        }
        .menuStyle(.button)
        .fixedSize()
        .help("Choose what this button does")
    }

    @ViewBuilder
    private var currentLabel: some View {
        let action = state.effectiveAction(for: button, app: app)
        let inherited = app != nil && explicit == nil
        switch action {
        case .keyCombo(let combo):
            Text(combo.displayString + (inherited ? "  (default)" : ""))
        case .media(let key):
            Label(key.title + (inherited ? " (default)" : ""), systemImage: key.symbolName)
        default:
            Text(action.summary(for: button) + (inherited ? " (default)" : ""))
        }
    }

    @ViewBuilder
    private func checkmarked(_ title: String, _ on: Bool) -> some View {
        if on { Label(title, systemImage: "checkmark") } else { Text(title) }
    }
}

/// Captures the next key press (with modifiers) as a shortcut. Esc cancels.
struct ShortcutRecorder: View {
    let onCapture: (KeyCombo) -> Void
    let onCancel: () -> Void
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 6) {
            KeyPill(text: "Type a shortcut…", highlighted: true)
            Button {
                onCancel()
            } label: {
                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Cancel (Esc)")
        }
        .onAppear(perform: install)
        .onDisappear(perform: remove)
    }

    private func install() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if event.keyCode == 53, flags.isEmpty { // Esc
                onCancel()
                return nil
            }
            var mods: ModifierSet = []
            if flags.contains(.command) { mods.insert(.command) }
            if flags.contains(.option) { mods.insert(.option) }
            if flags.contains(.control) { mods.insert(.control) }
            if flags.contains(.shift) { mods.insert(.shift) }
            onCapture(KeyCombo(keyCode: event.keyCode, modifiers: mods))
            return nil
        }
    }

    private func remove() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
