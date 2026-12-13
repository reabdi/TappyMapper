import AppKit
import SwiftUI
import TappyCore

/// The popover under the menu-bar icon: status, current mappings, Settings, Quit.
struct MenuBarView: View {
    @ObservedObject var state: AppState
    var openSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "hand.tap.fill")
                    .font(.title2)
                    .foregroundStyle(state.isRemapping ? Color.accentColor : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("BOOX Tappy").font(.headline)
                    StatusBadge(state: state).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(12)

            Divider()

            if state.config.knownButtons.isEmpty {
                Text("No buttons set up yet.")
                    .foregroundStyle(.secondary)
                    .padding(12)
            } else {
                VStack(spacing: 8) {
                    ForEach(state.config.knownButtons, id: \.self) { button in
                        HStack(spacing: 10) {
                            KeycapView(label: state.label(for: button), size: 24)
                            Text(button.title(label: state.label(for: button)))
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            Text(currentAction(button).summary(for: button))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                .padding(12)
            }

            if !state.permissionsGranted {
                Divider()
                Button {
                    state.requestPermissions()
                    openSettings()
                } label: {
                    Label("Permissions needed…", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
                .buttonStyle(MenuRowStyle())
            }

            Divider()
            Button("Settings…", action: openSettings)
                .buttonStyle(MenuRowStyle())
                .keyboardShortcut(",")
            Button("Quit TappyMapper") { NSApp.terminate(nil) }
                .buttonStyle(MenuRowStyle())
                .keyboardShortcut("q")
        }
        .frame(width: 300)
        .padding(.vertical, 4)
    }

    private func currentAction(_ button: ButtonID) -> Action {
        state.effectiveAction(for: button, app: NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
    }
}

/// Full-width, hover-highlighted rows like a native menu.
struct MenuRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Row(configuration: configuration)
    }

    private struct Row: View {
        let configuration: Configuration
        @State private var hover = false

        var body: some View {
            configuration.label
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(hover ? Color.accentColor.opacity(0.85) : .clear)
                        .padding(.horizontal, 5)
                )
                .foregroundStyle(hover ? Color.white : Color.primary)
                .contentShape(Rectangle())
                .onHover { hover = $0 }
        }
    }
}
