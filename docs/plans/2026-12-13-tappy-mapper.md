# TappyMapper Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A macOS menu-bar app that seizes the BOOX Tappy and remaps its buttons to keys, combos, media keys, or nothing, with optional per-app rules.

**Architecture:** SwiftPM package. `TappyCore` library holds pure, unit-tested logic: models, HID value decoding, mapping resolution, press tracking, and config storage. The `TappyMapper` executable holds the system glue (IOHIDManager seize, CGEvent/NSEvent output, permissions) and the SwiftUI UI. A shell script wraps the binary into an ad-hoc-signed `.app`.

**Hardware:** Tappy has 2 physical buttons and 4 swappable keycaps (✕ ○ ♥ ☕), so a button's shape label is whichever cap the user has fitted and can be changed in Settings. The device's consumer report lists 4 usages (Vol−, Vol+, Prev, Next), more than 2 buttons need. A button may send different codes per press type or mode; Task 5 records what each sends.

**Tech Stack:** Swift 6.4, SwiftUI (`MenuBarExtra`, `Settings`), IOKit HID, CoreGraphics events, XCTest. macOS 27 target (`.macOS(.v14)` floor).

**Spec:** `docs/specs/2026-12-13-tappy-mapper-design.md`

## Global Constraints

- Match only the device with VID `0x2B54`, PID `0x1600`. Never touch other HID devices.
- Seize with `kIOHIDOptionsTypeSeizeDevice`. Release on disconnect and on app quit.
- If Input Monitoring or Accessibility is missing, or the seize fails: don't seize, show the status, and leave the Tappy working normally.
- Config lives in JSON at `~/Library/Application Support/TappyMapper/config.json`.
- Bundle ID `com.local.TappyMapper`, `LSUIElement = true` (menu bar only, no Dock icon).
- Digitizer-only buttons can't be remapped. The Detect flow must say: "This button sends a screen tap, which macOS ignores — it can't be remapped on the Mac."

## Review Focus

1. **Mapping or frontmost app changes while a button is held.** The release must match the press: same action, and modifiers released. → `PressTrackerTests.test_releaseUsesActionResolvedAtPress` (Task 3)
2. **Corrupt or old config file.** The app starts with defaults and keeps the bad file as `config.json.bak` instead of crashing. → `ConfigStoreTests.test_corruptFileFallsBackAndBacksUp` (Task 4)
3. **Tappy sleeps or disconnects and reconnects while the app runs.** It's re-seized automatically and the status updates. → manual check in Task 5 Step 4
4. **App quits or crashes while seized.** The Tappy works normally again. The kernel drops a seize on process exit, and `applicationWillTerminate` releases it explicitly. → manual check in Task 8 Step 3
5. **Keyboard rollover / empty usages (0, 1, `0xFFFFFFFF`) and modifier-only reports.** These are not treated as button presses. → `ButtonDecoderTests.test_ignoresRolloverAndEmptyUsages` (Task 2)

---

### Task 1: Package scaffold + models

**Files:**
- Create: `Package.swift`, `.gitignore`, `Sources/TappyCore/Models.swift`, `Tests/TappyCoreTests/ModelsTests.swift`, `Sources/TappyMapper/main.swift` (placeholder `print`)

**Interfaces:**
- Produces:
  - `struct ButtonID: Hashable, Codable { let usagePage: UInt32; let usage: UInt32; var displayName: String }`. `displayName` gives known names: page 0x0C usage 0xE9 "Volume Up", 0xEA "Volume Down", 0xB5 "Next Track", 0xB6 "Previous Track". Keyboard page 0x07 → "Key 0x%02X" or a known name from Task 2's table.
  - `struct KeyCombo: Hashable, Codable { let keyCode: UInt16; let modifiers: ModifierSet }`, where `struct ModifierSet: OptionSet, Hashable, Codable` has `.command, .option, .control, .shift`.
  - `enum MediaKey: String, Codable, CaseIterable { case volumeUp, volumeDown, mute, playPause, next, previous, brightnessUp, brightnessDown }`
  - `enum Action: Hashable, Codable { case original, none, keyCombo(KeyCombo), media(MediaKey) }`
  - `struct Config: Codable, Equatable { var version: Int = 1; var knownButtons: [ButtonID]; var global: [ButtonID: Action]; var perApp: [String: [ButtonID: Action]]; var labels: [ButtonID: ButtonLabel] }` (perApp key = bundle ID), with `static let empty`.
  - `enum ButtonLabel: String, Codable, CaseIterable { case cross = "✕", circle = "○", heart = "♥", coffee = "☕" }`: the 4 swappable keycap shapes; the user picks which cap sits on each button.

- [ ] **Step 1:** `git init` in `TappyMapper/`. Write `Package.swift` with targets `TappyCore` (library), `TappyMapper` (executable, depends on TappyCore), and `TappyCoreTests`. `.gitignore`: `.build/`, `build/`.
- [ ] **Step 2: Failing test** `test_configRoundTripsThroughJSON`: a Config with one global `.keyCombo(KeyCombo(keyCode: 124, modifiers: [.command]))`, one label `.heart`, one perApp `"com.apple.iWork.Keynote"` → `.media(.next)`, and `.none` and `.original` entries. Encode then decode, and assert equal.
- [ ] **Step 3:** `swift test` → FAIL (types missing).
- [ ] **Step 4:** Implement `Models.swift`. Encode dictionaries keyed by `ButtonID` as arrays of `{button, action}` pairs so the JSON stays readable.
- [ ] **Step 5:** `swift test` → PASS. `swift build` → builds.
- [ ] **Step 6:** Commit `feat: package scaffold and core models`.

### Task 2: ButtonDecoder + HID→keycode table

**Files:**
- Create: `Sources/TappyCore/ButtonDecoder.swift`, `Sources/TappyCore/HIDKeyTable.swift`, `Tests/TappyCoreTests/ButtonDecoderTests.swift`

**Interfaces:**
- Consumes: `ButtonID` (Task 1)
- Produces:
  - `enum DecodedInput: Equatable { case press(ButtonID), release(ButtonID), touch, ignored }`
  - `struct ButtonDecoder { mutating func decode(usagePage: UInt32, usage: UInt32, value: Int) -> DecodedInput }`
  - `enum HIDKeyTable { static func macKeyCode(forKeyboardUsage: UInt32) -> UInt16?; static func name(forKeyboardUsage: UInt32) -> String? }`, covering letters, digits, arrows (0x4F–0x52 → 124, 123, 125, 126), Return, Space, Escape, Tab, PageUp/PageDown (0x4B/0x4E → 116/121), Home/End.

- [ ] **Step 1: Failing tests:**
  - `test_consumerPressAndRelease`: (0x0C, 0xB5, 1) → `.press(ButtonID(0x0C, 0xB5))`; value 0 → `.release`.
  - `test_keyboardKeyPress`: (0x07, 0x4F, 1) → `.press`.
  - `test_ignoresRolloverAndEmptyUsages`: usages 0, 1, 0xFFFFFFFF on page 0x07 → `.ignored`; modifier usages 0xE0–0xE7 → `.ignored`.
  - `test_digitizerReportsTouch`: page 0x0D, any usage, value 1 → `.touch`; value 0 → `.ignored`.
  - `test_unknownPageIgnored`: page 0x01 → `.ignored`.
  - `test_keyTableArrows`: `macKeyCode(forKeyboardUsage: 0x4F) == 124`, `0x50 == 123`.
- [ ] **Step 2:** `swift test --filter ButtonDecoderTests` → FAIL.
- [ ] **Step 3:** Implement. The decoder is stateless apart from the struct; the release path is just value 0.
- [ ] **Step 4:** `swift test` → PASS.
- [ ] **Step 5:** Commit `feat: decode Tappy HID values into button events`.

### Task 3: MappingEngine + PressTracker

**Files:**
- Create: `Sources/TappyCore/MappingEngine.swift`, `Tests/TappyCoreTests/MappingEngineTests.swift`

**Interfaces:**
- Consumes: `Config`, `ButtonID`, `Action` (Task 1)
- Produces:
  - `func resolve(_ button: ButtonID, config: Config, frontmostBundleID: String?) -> Action`. Order: perApp[bundle][button] → global[button] → `.original`.
  - `struct PressTracker { mutating func press(_ b: ButtonID, action: Action); mutating func release(_ b: ButtonID) -> Action? }` remembers the action resolved at press time.

- [ ] **Step 1: Failing tests:**
  - `test_perAppOverridesGlobal`, `test_fallsBackToGlobal`, `test_unmappedIsOriginal`, `test_nilFrontmostUsesGlobal`.
  - `test_releaseUsesActionResolvedAtPress`: press with a combo, then change the config, then `release` returns the original combo. A second `release` → nil.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat: mapping resolution with per-app overrides`.

### Task 4: ConfigStore

**Files:**
- Create: `Sources/TappyCore/ConfigStore.swift`, `Tests/TappyCoreTests/ConfigStoreTests.swift`

**Interfaces:**
- Produces: `final class ConfigStore { init(fileURL: URL); func load() -> Config; func save(_ c: Config) throws; static var defaultURL: URL }`. `save` writes atomically and creates the directory.

- [ ] **Step 1: Failing tests** (temp dir): `test_missingFileGivesEmpty`, `test_saveThenLoad`, `test_corruptFileFallsBackAndBacksUp`. In that last one, write `"{not json"`, then `load() == .empty` and `config.json.bak` exists with the bad bytes.
- [ ] **Step 2:** FAIL → **Step 3:** implement → **Step 4:** PASS.
- [ ] **Step 5:** Commit `feat: persist config as JSON`.

### Task 5: HIDController (system glue)

**Files:**
- Create: `Sources/TappyMapper/HIDController.swift`, `Sources/TappyMapper/Permissions.swift`

**Interfaces:**
- Consumes: `ButtonDecoder`, `DecodedInput` (Task 2)
- Produces:
  - `enum DeviceStatus: Equatable { case notFound, connected(seized: Bool), permissionMissing(String) }`
  - `@MainActor final class HIDController { var onInput: (DecodedInput) -> Void; var onStatus: (DeviceStatus) -> Void; func start(); func stop() }`
  - `enum Permissions { static var inputMonitoring: Bool; static var accessibility: Bool; static func requestInputMonitoring(); static func promptAccessibility() }`. These use `IOHIDCheckAccess`/`IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)` and `AXIsProcessTrustedWithOptions`.

- [ ] **Step 1:** Implement `HIDController`:
  - `IOHIDManager` matching `{VendorID: 0x2B54, ProductID: 0x1600}`, scheduled on the main run loop.
  - On device match: `IOHIDDeviceOpen(device, kIOHIDOptionsTypeSeizeDevice)` only if both permissions are granted. On failure, report `.connected(seized: false)`.
  - Register an input-value callback that feeds the decoder.
  - On device removal: `.notFound`.
  - `stop()` closes the seized device and the manager.
- [ ] **Step 2:** Temporary debug hook in `main.swift`: start the controller and print `DecodedInput` and status changes. `swift run TappyMapper`.
- [ ] **Step 3: Manual check (user presses buttons):** each Tappy button prints `.press`/`.release` or `.touch`. While running, the original key/volume action no longer happens. Record the observed `ButtonID`s in `docs/tappy-buttons.md`.
- [ ] **Step 4: Manual check:** turn the Tappy off and on while running → status goes to `notFound`, then `connected(seized: true)` again.
- [ ] **Step 5:** Commit `feat: seize Tappy via IOHIDManager`.

### Task 6: EventOutput

**Files:**
- Create: `Sources/TappyMapper/EventOutput.swift`

**Interfaces:**
- Consumes: `Action`, `KeyCombo`, `MediaKey`, `HIDKeyTable` (Tasks 1–2)
- Produces: `enum EventOutput { static func perform(_ action: Action, for button: ButtonID, down: Bool) }`
  - `.keyCombo`: `CGEvent(keyboardEventSource:virtualKey:keyDown:)` with flags from the modifiers, posted to `.cghidEventTap`.
  - `.media`: `NSEvent.otherEvent(with: .systemDefined, …, subtype: 8, data1: (NX_KEYTYPE << 16) | ((down ? 0xA : 0xB) << 8))` → `cgEvent?.post(tap: .cghidEventTap)`. Uses NX_KEYTYPE_SOUND_UP 0, SOUND_DOWN 1, MUTE 7, PLAY 16, NEXT 17, PREVIOUS 18, BRIGHTNESS_UP 2, BRIGHTNESS_DOWN 3.
  - `.original`: consumer usages map back to their media key (0xE9 → volumeUp, 0xEA → volumeDown, 0xB5 → next, 0xB6 → previous). Keyboard usages go through `HIDKeyTable.macKeyCode` → key event. Unknown → nothing.
  - `.none`: nothing.
- [ ] **Step 1:** Implement. Wire the debug `main.swift`: decoder → `resolve` with a hard-coded config (Next Track → ⌘→), `PressTracker`, `EventOutput`.
- [ ] **Step 2: Manual check:** in TextEdit, the mapped button moves the cursor to the end of the line. An unmapped volume button still changes the volume (`.original` path).
- [ ] **Step 3:** Commit `feat: post remapped key and media events`.

### Task 7: App state + SwiftUI UI

**Files:**
- Create: `Sources/TappyMapper/AppState.swift`, `Sources/TappyMapper/TappyMapperApp.swift` (replaces `main.swift`), `Sources/TappyMapper/SettingsView.swift`, `Sources/TappyMapper/ShortcutRecorder.swift`

**Interfaces:**
- Consumes: everything above.
- Produces: `@MainActor final class AppState: ObservableObject { @Published var config: Config; @Published var status: DeviceStatus; @Published var detecting: Bool; @Published var lastDetectMessage: String?; @Published var pendingLabelFor: ButtonID? }`. It owns `HIDController`, `ConfigStore`, `PressTracker`, and `ButtonDecoder` flow. It saves on every config change.

- [ ] **Step 1:** `AppState` routing:
  - While `detecting`: a `.press` adds the button to `config.knownButtons` (if new), sets `pendingLabelFor = button` so the UI asks "Which key was that? ✕ ○ ♥ ☕", stores the answer in `config.labels`, and stops detecting; nothing is posted. `.touch` sets the digitizer message from Global Constraints.
  - Otherwise: press → `resolve(…, frontmostBundleID: NSWorkspace.shared.frontmostApplication?.bundleIdentifier)`, track it, then `EventOutput.perform(down: true)`; release → `tracker.release` → `perform(down: false)`.
- [ ] **Step 2:** `TappyMapperApp`:
  - `MenuBarExtra` (SF Symbol `hand.tap`, hollow when not seized). Menu: status line, "Settings…", "Quit".
  - `NSApplicationDelegateAdaptor` whose `applicationWillTerminate` calls `hid.stop()`.
- [ ] **Step 3:** `SettingsView`:
  - Permissions banner with buttons that open the panes, when either permission is missing.
  - "Detect button" button.
  - List of `knownButtons`, titled by their shape label (big glyph ✕ ○ ♥ ☕), with `displayName` as a subtitle, each with a Picker: Original / Do nothing / Key combo… / Media key ▸.
  - "Per-app rules" section: add an app from running apps (`NSWorkspace.runningApplications` with bundle IDs), then the same rows scoped to that app, with "Use global" as the default.
- [ ] **Step 4:** `ShortcutRecorder`: a field that, while focused, uses an `NSEvent.addLocalMonitorForEvents(.keyDown)` to capture keyCode + modifierFlags into a `KeyCombo`, and shows it as e.g. "⌘→". Esc cancels.
- [ ] **Step 5:** `swift build` → no errors; `swift test` → all PASS.
- [ ] **Step 6:** Commit `feat: menu bar app and settings UI`.

### Task 8: Bundle + end-to-end check

**Files:**
- Create: `scripts/bundle.sh`, `Resources/Info.plist`

- [ ] **Step 1:** `Info.plist`: `CFBundleIdentifier com.local.TappyMapper`, `CFBundleExecutable TappyMapper`, `LSUIElement true`, `LSMinimumSystemVersion 14.0`. `bundle.sh` runs `swift build -c release`, assembles `build/TappyMapper.app/Contents/{MacOS,Info.plist}`, then `codesign --force --sign - build/TappyMapper.app`.
- [ ] **Step 2:** `./scripts/bundle.sh && open build/TappyMapper.app` → menu-bar icon appears with no Dock icon; permission prompts appear.
- [ ] **Step 3: Manual end-to-end** (user presses buttons):
  - Detect all buttons.
  - Map one to ⌘→ globally and one to "Do nothing".
  - Add a Preview rule mapping a button to Page Down.
  - Verify in TextEdit and Preview.
  - Quit the app → buttons behave as factory again.
  - Relaunch → mappings persist.
- [ ] **Step 4:** Add a `README.md` covering how to build and run, the permissions, and the digitizer limitation. Commit `chore: app bundle script and README`.
