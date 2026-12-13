import AppKit
import Combine
import TappyCore

/// Ties the Tappy, the mapping config and the UI together.
@MainActor
final class AppState: ObservableObject {
    @Published var config: Config {
        didSet {
            guard config != oldValue else { return }
            persist()
            hid?.setKnownButtons(config.knownButtons)
        }
    }
    @Published var status: DeviceStatus = .notFound
    @Published var detecting = false
    @Published var touchOnlyWarning = false
    /// A button just detected that still needs its keycap shape picked.
    @Published var pendingLabelFor: ButtonID?
    @Published var inputMonitoringGranted = Permissions.inputMonitoring
    @Published var accessibilityGranted = Permissions.accessibility
    @Published var lastSaveError: String?
    /// The one action menu currently recording a shortcut, if any.
    @Published var recordingTarget: RecordingTarget?

    private let store: ConfigStore?
    private let hid: HIDController?
    private var router = InputRouter()
    private var permissionTimer: Timer?
    private var activationObserver: NSObjectProtocol?

    init(store: ConfigStore? = ConfigStore(), startHID: Bool = true) {
        self.store = store
        self.config = store?.load() ?? .empty
        self.hid = startHID ? HIDController() : nil
        guard let hid else { return }
        hid.onStatus = { [weak self] status in
            guard let self else { return }
            if status != .connected(seized: true) { self.releaseHeldKeys() }
            self.status = status
        }
        hid.onInput = { [weak self] in self?.handle($0, modifiers: $1) }
        hid.setKnownButtons(config.knownButtons)
        hid.start()
        startPermissionWatch()
        // First run: ask for Input Monitoring now; Accessibility is asked for once that's granted,
        // so macOS doesn't stack two prompts.
        if !Permissions.inputMonitoring {
            Permissions.requestInputMonitoring()
        } else if !Permissions.accessibility {
            Permissions.promptAccessibility()
        }
    }

    /// Demo state for screenshots and previews.
    static func demo(status: DeviceStatus = .connected(seized: true), buttons: Bool = true, permissions: Bool = true) -> AppState {
        let s = AppState(store: nil, startHID: false)
        s.status = status
        s.inputMonitoringGranted = permissions
        s.accessibilityGranted = permissions
        guard buttons else { return s }
        let next = ButtonID(0x0C, 0xB5), prev = ButtonID(0x0C, 0xB6)
        var c = Config.empty
        c.knownButtons = [prev, next]
        c.labels = [prev: .heart, next: .coffee]
        c.global = [next: .keyCombo(KeyCombo(keyCode: 124, modifiers: [.command])), prev: .keyCombo(KeyCombo(keyCode: 123, modifiers: [.command]))]
        c.perApp["com.apple.Preview"] = [next: .keyCombo(KeyCombo(keyCode: 121)), prev: .keyCombo(KeyCombo(keyCode: 116))]
        c.perApp["com.apple.Music"] = [next: .media(.playPause)]
        s.config = c
        return s
    }

    // MARK: Status

    var isRemapping: Bool { status == .connected(seized: true) }
    var permissionsGranted: Bool { inputMonitoringGranted && accessibilityGranted }

    var statusTitle: String {
        switch status {
        case .connected(seized: true): return "Connected"
        case .connected(seized: false): return "Connected — not remapping"
        case .permissionMissing: return "Waiting for permission"
        case .notFound: return "Not connected"
        }
    }

    var statusDetail: String {
        switch status {
        case .connected(seized: true): return "Your mappings are active."
        case .connected(seized: false): return "TappyMapper couldn't take over the Tappy's buttons. It works as usual for now."
        case .permissionMissing(let missing): return "Allow \(missing) so TappyMapper can remap the buttons."
        case .notFound: return "Turn on your Tappy and connect it over Bluetooth."
        }
    }

    // MARK: Input

    /// Sends key-ups for anything still held, so no key stays stuck down.
    private func releaseHeldKeys() {
        for (action, button) in router.releaseAll() {
            EventOutput.perform(action, for: button, down: false)
        }
    }

    private func handle(_ input: DecodedInput, modifiers: ModifierSet) {
        let frontmost = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        router.detecting = detecting
        let effect = router.handle(input, config: &config, frontmostBundleID: frontmost, heldModifiers: modifiers)
        detecting = router.detecting
        switch effect {
        case .perform(let action, let button, let down):
            EventOutput.perform(action, for: button, down: down)
        case .detected(let button):
            touchOnlyWarning = false
            pendingLabelFor = button
        case .touchDetected:
            touchOnlyWarning = true
        case .nothing:
            break
        }
    }

    func startDetect() {
        touchOnlyWarning = false
        pendingLabelFor = nil
        detecting = true
    }

    func cancelDetect() {
        detecting = false
        touchOnlyWarning = false
        pendingLabelFor = nil
    }

    // MARK: Editing

    func label(for button: ButtonID) -> ButtonLabel? { config.labels[button] }

    func setLabel(_ label: ButtonLabel?, for button: ButtonID) {
        config.labels[button] = label
    }

    /// The action set directly in this scope (nil app = defaults), or nil if none is set.
    func explicitAction(for button: ButtonID, app: String?) -> Action? {
        if let app { return config.perApp[app]?[button] }
        return config.global[button]
    }

    /// The action that applies in this scope, after falling back.
    func effectiveAction(for button: ButtonID, app: String?) -> Action {
        resolve(button, config: config, frontmostBundleID: app)
    }

    /// nil removes the setting (defaults: back to the Tappy's original input; app: back to defaults).
    func setAction(_ action: Action?, for button: ButtonID, app: String?) {
        if let app {
            var rules = config.perApp[app] ?? [:]
            rules[button] = action
            config.perApp[app] = rules
        } else {
            config.global[button] = action
        }
    }

    func forget(_ button: ButtonID) {
        config.knownButtons.removeAll { $0 == button }
        config.global[button] = nil
        config.labels[button] = nil
        for app in config.perApp.keys { config.perApp[app]?[button] = nil }
    }

    var appRuleIDs: [String] {
        config.perApp.keys.sorted { AppInfo(bundleID: $0).name.localizedCaseInsensitiveCompare(AppInfo(bundleID: $1).name) == .orderedAscending }
    }

    func addApp(_ bundleID: String) {
        if config.perApp[bundleID] == nil { config.perApp[bundleID] = [:] }
    }

    func removeApp(_ bundleID: String) {
        config.perApp[bundleID] = nil
    }

    // MARK: Permissions

    func requestPermissions() {
        if !Permissions.inputMonitoring { Permissions.requestInputMonitoring() }
        if !Permissions.accessibility { Permissions.promptAccessibility() }
    }

    /// Polls only while a permission is missing. A permission revoked later is noticed the next
    /// time TappyMapper's menu or window is opened, which restarts the polling.
    private func startPermissionWatch() {
        if activationObserver == nil {
            activationObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.recheckPermissions() }
            }
        }
        guard !Permissions.allGranted, permissionTimer == nil else { return }
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.recheckPermissions() }
        }
    }

    func recheckPermissions() {
        let im = Permissions.inputMonitoring, ax = Permissions.accessibility
        let changed = im != inputMonitoringGranted || ax != accessibilityGranted
        if im && !inputMonitoringGranted && !ax { Permissions.promptAccessibility() }
        inputMonitoringGranted = im
        accessibilityGranted = ax
        if im && ax {
            permissionTimer?.invalidate()
            permissionTimer = nil
        } else {
            startPermissionWatch()
        }
        // Newly granted: re-open the Tappy so remapping starts.
        if changed {
            releaseHeldKeys()
            hid?.restart()
        }
    }

    func shutdown() {
        permissionTimer?.invalidate()
        releaseHeldKeys()
        hid?.stop()
    }

    private func persist() {
        guard let store else { return }
        do {
            try store.save(config)
            lastSaveError = nil
        } catch {
            lastSaveError = error.localizedDescription
        }
    }
}

/// Which action menu (button, and app rule or nil for defaults) is recording a shortcut.
struct RecordingTarget: Equatable {
    let button: ButtonID
    let app: String?
}

/// Display name and icon for an app bundle ID.
struct AppInfo {
    let bundleID: String

    var url: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) }

    var name: String {
        guard let url else { return bundleID }
        return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
    }

    var icon: NSImage {
        guard let url else { return NSWorkspace.shared.icon(for: .application) }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}
