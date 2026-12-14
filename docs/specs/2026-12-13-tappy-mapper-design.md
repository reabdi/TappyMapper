> **Status: Superseded (2026-12-13).** This is the original design. It took
> over the whole Tappy with `IOHIDDeviceOpen(kIOHIDOptionsTypeSeizeDevice)`,
> which macOS does not allow an ordinary app to do for a keyboard-type device.
> The shipped app instead remaps the Tappy's own keys to spare keys with
> `hidutil` (for the Tappy only) and hides them with an event tap; see
> [Limits](../../README.md#limits) in the README. Kept for reference.

# TappyMapper — design

Date: 2026-12-13 · Status: approved (short design)

## Intent
The BOOX Tappy (BLE page-turner remote) has no way to change what its buttons do. Build a macOS menu-bar app that remaps the Tappy's buttons on this Mac, filling in the missing configuration feature. Mac only: the Tappy itself is not reprogrammed, and its behaviour on BOOX tablets is unchanged.

## Goals
- Menu-bar app showing Tappy connection status.
- Settings window: one row per button. "Detect" learns a button by pressing it; then pick an output: key, key combo (e.g. ⌘→), media key, or "do nothing".
- Optional per-app rules (e.g. Keynote → next slide, Preview → scroll).
- While running, the Tappy's original input is suppressed so only the mapped action fires; quitting restores default behaviour.
- Mappings persist between launches.

## Non-goals
- Writing config to the Tappy / BLE GATT reverse-engineering.
- Supporting other remotes (could come later; nothing should block it).

## Anti-goals
- Interfering with the built-in keyboard or any other device.
- Leaving the Tappy unusable or "stuck seized" after the app quits or crashes.

## Constraints / findings
- Device: VID 0x2B54, PID 0x1600, BLE HID. Reports: keyboard (report 2, modifiers + 1 key), single-touch digitizer (report 1), consumer (report 3: Vol−, Vol+, Scan Prev, Scan Next).
- macOS ignores digitizer (touch) input. Buttons that only send touch reports cannot be remapped on the Mac. The Detect flow must say so clearly when it happens.
- Needs Input Monitoring (read HID) and Accessibility (post synthetic events) permission.
- Toolchain: Swift 6.4, Xcode, macOS 27.

## Approaches
1. **Native Swift app with IOHIDManager seize + CGEvent posting (picked).** Self-contained, no third-party installs. Uses `IOHIDDeviceOpen(kIOHIDOptionsTypeSeizeDevice)` to swallow the Tappy's own events, then reads raw values and posts the mapped events. Trade-off: must handle permissions and seize/release ourselves.
2. UI that writes Karabiner-Elements config. Robust remapping engine, but requires installing Karabiner and its driver; the UI becomes a config editor for someone else's tool.
3. hidutil UserKeyMapping. Built in, but key→key only per device: no combos, media output, or per-app rules.

The user approved approach 1.

## Design
- **HID layer:** matches VID/PID, seizes the device on connect, releases it on disconnect or quit. Emits button events identified as `(usagePage, usage)`. Watches connect/disconnect.
- **Mapping engine:** `[ButtonID: Action]` plus optional per-app overrides keyed by bundle ID (frontmost app via NSWorkspace). Action = key combo (keyCode + modifiers) | media key | none. Pure logic, unit tested.
- **Output:** CGEvent for keys/combos; NSEvent systemDefined (NX_KEYTYPE_*) for media keys.
- **Persistence:** JSON in Application Support.
- **UI:** SwiftUI `MenuBarExtra` (status + Settings + Quit) and a Settings window with button rows, Detect, an action picker, a shortcut recorder, and a per-app rules section. Shows permission prompts and status.
- **Safety:** if seize fails or permissions are missing, don't seize: show the status and leave the Tappy working normally.

## Left to the builder
Project layout (SwiftPM executable packaged into a .app via script vs Xcode project), shortcut-recorder implementation details, and the icon.
