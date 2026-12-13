import AppKit
import SwiftUI
import TappyCore

enum SidebarItem: Hashable {
    case buttons
    case app(String)
}

struct SettingsView: View {
    @ObservedObject var state: AppState
    @State var selection: SidebarItem? = .buttons

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 280)
        } detail: {
            switch selection ?? .buttons {
            case .buttons:
                MappingPane(state: state, app: nil)
            case .app(let id):
                MappingPane(state: state, app: id)
            }
        }
        .frame(minWidth: 720, minHeight: 500)
        .sheet(isPresented: detectSheetShown) {
            DetectSheet(state: state)
        }
        // Closing the window must not leave detect mode or a shortcut recorder running:
        // the next Tappy press would be swallowed as a "detection", or keys captured unseen.
        .onDisappear {
            state.cancelDetect()
            state.recordingTarget = nil
        }
    }

    private var detectSheetShown: Binding<Bool> {
        Binding(
            get: { state.detecting || state.pendingLabelFor != nil },
            set: { if !$0 { state.cancelDetect() } }
        )
    }

    private var sidebar: some View {
        List(selection: $selection) {
            Section("Tappy") {
                Label("Buttons", systemImage: "hand.tap")
                    .tag(SidebarItem.buttons)
            }
            Section("App Rules") {
                ForEach(state.appRuleIDs, id: \.self) { id in
                    let info = AppInfo(bundleID: id)
                    Label {
                        Text(info.name)
                    } icon: {
                        Image(nsImage: info.icon).resizable().frame(width: 18, height: 18)
                    }
                    .tag(SidebarItem.app(id))
                    .contextMenu {
                        Button("Remove Rule", role: .destructive) { remove(id) }
                    }
                }
                if state.appRuleIDs.isEmpty {
                    Text("None yet")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .selectionDisabled()
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 0) {
                AddAppMenu(state: state) { selection = .app($0) }
                Spacer()
                if isAppSelected {
                    Button {
                        if case .app(let id) = selection { remove(id) }
                    } label: {
                        Image(systemName: "minus").frame(width: 24, height: 20)
                    }
                    .buttonStyle(.borderless)
                    .help("Remove the selected app rule")
                }
            }
            .padding(8)
        }
    }

    private var isAppSelected: Bool {
        if case .app = selection { return true }
        return false
    }

    private func remove(_ id: String) {
        if selection == .app(id) { selection = .buttons }
        state.removeApp(id)
    }
}

/// "+" menu listing running apps, plus a file picker for any other app.
struct AddAppMenu: View {
    @ObservedObject var state: AppState
    let onAdd: (String) -> Void

    var body: some View {
        Menu {
            let apps = runningApps
            if !apps.isEmpty {
                Section("Running Apps") {
                    ForEach(apps, id: \.bundleIdentifier) { app in
                        Button {
                            add(app.bundleIdentifier!)
                        } label: {
                            Label {
                                Text(app.localizedName ?? app.bundleIdentifier!)
                            } icon: {
                                if let icon = app.icon { Image(nsImage: icon) }
                            }
                        }
                    }
                }
                Divider()
            }
            Button("Choose App…", action: chooseApp)
        } label: {
            Label("Add App Rule", systemImage: "plus")
                .labelStyle(.titleAndIcon)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Add an app rule")
    }

    private var runningApps: [NSRunningApplication] {
        let existing = Set(state.config.perApp.keys)
        let own = Bundle.main.bundleIdentifier
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil }
            .filter { !existing.contains($0.bundleIdentifier!) && $0.bundleIdentifier != own }
            .sorted { ($0.localizedName ?? "").localizedCaseInsensitiveCompare($1.localizedName ?? "") == .orderedAscending }
    }

    private func add(_ id: String) {
        state.addApp(id)
        onAdd(id)
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Add Rule"
        guard panel.runModal() == .OK, let url = panel.url,
              let id = Bundle(url: url)?.bundleIdentifier else { return }
        add(id)
    }
}

/// The list of Tappy buttons and what each one does, for the defaults or for one app.
struct MappingPane: View {
    @ObservedObject var state: AppState
    let app: String?

    var body: some View {
        Form {
            Section {
                DeviceHeader(state: state)
            }
            if !state.permissionsGranted {
                Section {
                    PermissionsBox(state: state)
                }
            }
            if state.config.knownButtons.isEmpty {
                Section {
                    emptyState
                }
            } else {
                Section {
                    ForEach(state.config.knownButtons, id: \.self) { button in
                        ButtonRow(state: state, button: button, app: app)
                    }
                } header: {
                    Text(app == nil ? "Buttons" : "Buttons in \(AppInfo(bundleID: app!).name)")
                } footer: {
                    Text(footer)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(app.map { AppInfo(bundleID: $0).name } ?? "Buttons")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    state.startDetect()
                } label: {
                    Label("Detect Button", systemImage: "dot.radiowaves.left.and.right")
                        .labelStyle(.titleAndIcon)
                }
                .help("Press a Tappy button to add it")
            }
        }
    }

    private var footer: String {
        app == nil
            ? "These apply everywhere unless an app rule says otherwise. Each Tappy button can send more than one signal — press Detect Button to add any that are missing."
            : "Rules here apply only while \(AppInfo(bundleID: app!).name) is the front app. Anything left on “Use Default” follows the Buttons page."
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "hand.tap")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(.secondary)
            Text("No buttons yet")
                .font(.headline)
            Text("Click Detect Button, then press a button on your Tappy.")
                .foregroundStyle(.secondary)
            Button("Detect Button") { state.startDetect() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}

struct DeviceHeader: View {
    @ObservedObject var state: AppState

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: [Color(white: 0.32), Color(white: 0.16)], startPoint: .top, endPoint: .bottom))
                Image(systemName: "hand.tap.fill")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(.white)
            }
            .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text("BOOX Tappy").font(.title3.weight(.semibold))
                StatusBadge(state: state)
                    .font(.callout)
                Text(state.statusDetail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }
}

struct PermissionsBox: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("TappyMapper needs two permissions", systemImage: "lock.shield")
                .font(.headline)
            Text("Until both are on, the Tappy keeps working as it came.")
                .font(.callout)
                .foregroundStyle(.secondary)
            permissionRow(
                "Input Monitoring", "Read the Tappy's buttons.",
                granted: state.inputMonitoringGranted, open: Permissions.openInputMonitoringSettings
            )
            permissionRow(
                "Accessibility", "Send the keys you choose.",
                granted: state.accessibilityGranted, open: Permissions.openAccessibilitySettings
            )
            if !state.inputMonitoringGranted {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "info.circle").foregroundStyle(.secondary)
                    Text("Not in the Input Monitoring list? Click **+** under the list and choose TappyMapper, or drag it in from Finder. Then quit and reopen TappyMapper when macOS asks.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Button("Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func permissionRow(_ title: String, _ detail: String, granted: Bool, open: @escaping () -> Void) -> some View {
        HStack {
            Image(systemName: granted ? "checkmark.circle.fill" : "circle.dashed")
                .foregroundStyle(granted ? .green : .secondary)
                .font(.title3)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            if granted {
                Text("Allowed")
                    .fontWeight(.semibold)
                    .foregroundStyle(.green)
            } else {
                Button("Open Settings…") {
                    state.requestPermissions()
                    open()
                }
            }
        }
    }
}

struct ButtonRow: View {
    @ObservedObject var state: AppState
    let button: ButtonID
    let app: String?
    @State private var choosingCap = false

    var body: some View {
        HStack(spacing: 12) {
            Button {
                choosingCap = true
            } label: {
                KeycapView(label: state.label(for: button))
            }
            .buttonStyle(.plain)
            .help("Choose which keycap is on this button")
            .popover(isPresented: $choosingCap, arrowEdge: .bottom) {
                KeycapChooser(selected: state.label(for: button)) {
                    state.setLabel($0, for: button)
                    choosingCap = false
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(button.title(label: state.label(for: button)))
                Text("Sends \(button.displayName)")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            ActionPicker(state: state, button: button, app: app)
        }
        .padding(.vertical, 2)
        .contextMenu {
            Button("Forget This Button", role: .destructive) { state.forget(button) }
        }
    }

}

/// Popover grid of the four keycap shapes.
struct KeycapChooser: View {
    let selected: ButtonLabel?
    let onPick: (ButtonLabel) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Keycap on this button").font(.headline)
            HStack(spacing: 12) {
                ForEach(ButtonLabel.allCases, id: \.self) { label in
                    Button {
                        onPick(label)
                    } label: {
                        VStack(spacing: 5) {
                            KeycapView(label: label, size: 40)
                                .overlay(
                                    Circle().strokeBorder(Color.accentColor, lineWidth: 2)
                                        .opacity(label == selected ? 1 : 0)
                                )
                            Text(label.name).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
    }
}

/// Shown while waiting for a button press, then to pick the keycap.
struct DetectSheet: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(spacing: 16) {
            if let button = state.pendingLabelFor {
                labelPicker(for: button)
            } else {
                waiting
            }
        }
        .padding(28)
        .frame(width: 400)
    }

    private var waiting: some View {
        VStack(spacing: 14) {
            PulsingIcon()
            Text("Press a button on your Tappy")
                .font(.title3.weight(.semibold))
            if state.touchOnlyWarning {
                Label("This button sends a screen tap, which macOS ignores — it can't be remapped on the Mac.", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !state.isRemapping {
                Text(state.statusDetail)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                Text("TappyMapper is listening. Nothing else will happen when you press it.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button("Cancel") { state.cancelDetect() }
                .keyboardShortcut(.cancelAction)
                .padding(.top, 4)
        }
    }

    private func labelPicker(for button: ButtonID) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 34))
                .foregroundStyle(.green)
            Text("Found “\(button.displayName)”")
                .font(.title3.weight(.semibold))
            Text("Which keycap is on that button?")
                .foregroundStyle(.secondary)
            HStack(spacing: 14) {
                ForEach(ButtonLabel.allCases, id: \.self) { label in
                    Button {
                        state.setLabel(label, for: button)
                        state.pendingLabelFor = nil
                    } label: {
                        VStack(spacing: 6) {
                            KeycapView(label: label, size: 52)
                            Text(label.name).font(.callout).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
            Button("Skip") { state.pendingLabelFor = nil }
                .keyboardShortcut(.cancelAction)
        }
    }
}

struct PulsingIcon: View {
    @State private var on = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.accentColor.opacity(0.15))
                .frame(width: 76, height: 76)
                .scaleEffect(on ? 1.15 : 0.9)
                .opacity(on ? 0.4 : 1)
            Image(systemName: "hand.tap.fill")
                .font(.system(size: 30))
                .foregroundStyle(Color.accentColor)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) { on = true }
        }
    }
}
