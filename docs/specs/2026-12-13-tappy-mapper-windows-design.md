> **Status: Abandoned (2026-12-14).** Testing on Windows 11 23H2 (Intel
> AC 8265 adapter) showed the Tappy's HID-over-GATT service fails to start
> under Microsoft's hidbthle driver (code 10, STATUS_INTERNAL_ERROR), and
> Windows denies user-mode access to the 0x1812 service. No software-only
> path exists. Kept for reference.

# TappyMapper for Windows — design

Date: 2026-12-13 · Status: draft, awaiting approval

## Intent
The macOS TappyMapper works on the owner's real Tappy. Before the repo goes public, add a Windows
version so the same remote can be remapped on a Windows laptop. Same idea, same feel: a tray app
that turns the Tappy's buttons into whatever key, shortcut or media key you pick.

## Goals
- Tray icon (notification area) showing Tappy status: not connected / connected / connected but not remapping.
- Tray menu mirrors the Mac menu: status, one line per known button ("♥ Volume Up → Ctrl+→"), Settings…, Quit.
- Settings window with the same features as the Mac app:
  - one row per known button, with its keycap (✕ ○ ♥ ☕) and its action;
  - "Detect" learns a new button by pressing it (and times out / cancels like the Mac version);
  - actions: Original, Do nothing, Shortcut (recorded by pressing it), Media key;
  - per-app rules keyed by the program's exe name (e.g. `WINWORD.EXE`), with Add App Rule and remove.
- While running, the Tappy's own key is swallowed so only the mapped action fires. Other keyboards,
  including the laptop's own volume keys, keep working.
- Quitting or crashing leaves the Tappy working as it came.
- Settings persist between launches.

## Non-goals
- Sharing one config file between Mac and Windows (key codes differ; each OS keeps its own file).
- Brightness media keys (Windows has no brightness key event to send).
- An installer, auto-update, or "start with Windows" (can come later).
- Code signing (no paid certificate, same as the Mac version).

## Anti-goals
- Swallowing keys from any device other than the Tappy, even briefly lost presses on the laptop keyboard.
- Needing admin rights or a kernel driver.
- Changing the Mac app.

## Constraints / findings
- Device: VID 0x2B54, PID 0x1600, BLE HID. The owner's buttons send consumer-page Volume Down (0xEA)
  and Volume Up (0xE9); the Tappy can also send Scan Next/Prev (0xB5/0xB6) and keyboard-page keys.
- Windows has no per-device remap like `hidutil`. The workable no-driver method is:
  - **Raw Input** (`RegisterRawInputDevices`, `RIDEV_INPUTSINK`, consumer page 0x0C/0x01 and keyboard 0x01/0x06)
    tells which device a press came from (device path contains the VID/PID; BLE paths spell it
    differently from USB ones, e.g. `VID&022B54_PID&1600`, so match both).
  - A **low-level keyboard hook** (`WH_KEYBOARD_LL`) can block the resulting `VK_VOLUME_UP` etc.
  - The hook does not say which device sent a key, and the hook usually fires *before* the matching
    raw input arrives. So the hook must hold a candidate key briefly, wait for raw input to say
    "Tappy" or "not Tappy", then either run the mapping or replay the key with `SendInput`.
    Keys the app sends itself carry a marker in `dwExtraInfo` and always pass.
  - This ordering is the main risk and is only testable on real Windows with the real Tappy.
  - *(my call)* Only keys the Tappy could have produced are held: the consumer defaults
    (Vol+/Vol−/Next/Prev) plus the VK of each learned keyboard-page button. Every other key passes
    untouched. A held key whose raw input never answers within the hold window is **replayed, never
    dropped**. Target hold window ≤ 50 ms; the spike sets the real value.
- Low-level hooks cannot block keys going to programs running as administrator unless TappyMapper
  also runs as administrator. Documented, not worked around.
- *(my call)* Touch: the Tappy's digitizer reports may act as screen taps on Windows. The owner's
  buttons send consumer keys, so touch is not remapped or blocked; Detect says "this button sends a
  touch, which TappyMapper can't remap", as on the Mac.
- *(my call)* "Connected but not remapping" means the hook or Raw Input registration failed. No
  pause toggle (the Mac app has none).
- Windows removes hooks when a process dies, so a crash cannot leave keys swallowed.
- Unsigned exe triggers SmartScreen ("More info → Run anyway"). README note, as for Mac signing.
- Dev machine is an Apple Silicon Mac with no Windows VM. The Mac can build the exe and run all
  logic tests; running the app needs the owner's Windows laptop (or a Windows VM plus a USB
  Bluetooth dongle, since a VM can't use the Mac's built-in Bluetooth).

## Approaches
1. **C# / .NET tray app, WinForms (picked by the owner).** Native Win32 access through P/Invoke,
   one self-contained exe, buildable from the Mac.
2. Rust (windows-rs). Smaller binary, more hand-written UI code, awkward to cross-build from a Mac.
3. One cross-platform app replacing the Mac one. Throws away a working app.

Within approach 1, WinForms over WPF/WinUI (my call): simplest tray + form story, and it builds
from macOS with `EnableWindowsTargeting`.

## Design
- **Layout:** `windows/` folder in this repo.
  - `TappyCore.Win` — class library, `net10.0`, no Windows APIs: models, config JSON, action
    resolution, press tracking, detect routing, device-path matching, the hold-and-decide logic
    (given hook events and raw events with timestamps, decide swallow / map / replay). Ported from
    the Swift `TappyCore` and unit tested with xUnit on the Mac.
  - `TappyMapper.Win` — WinForms app, `net10.0-windows`: tray icon, settings form, Raw Input
    window, keyboard hook, `SendInput` output, foreground-exe lookup.
  - `TappyCore.Win.Tests` — xUnit.
- **Config:** `%APPDATA%\TappyMapper\config.json`, same shape as the Mac file, but shortcuts store a
  Windows virtual-key code plus Ctrl/Alt/Shift/Win. Unreadable file → kept as `.bak`, start empty.
- **Media keys:** Volume Up/Down, Mute, Play/Pause, Next, Previous, sent as VK media keys.
- **Shortcut names** shown Windows-style: "Ctrl+Shift+→".
- **Build:** `dotnet publish -r win-x64` and `-r win-arm64`, self-contained single file, from the Mac.
  Script `windows/build.sh`.
- **Step 0 — spike before building the app:** a tiny console exe that logs hook events and raw input
  (with timestamps and device paths) for the Tappy and the laptop's own volume keys. The owner runs
  it on the laptop and pastes the log. *(my call)* Builds land in `windows/dist/`; the owner copies
  them to the laptop by USB stick or cloud drive. The app also writes a diagnostics log to
  `%APPDATA%\TappyMapper\log.txt` so each test round can be checked from a pasted log. It settles the hold window length and whether the laptop's
  keys show up in raw input. Throwaway; not kept in the repo.
  *(my call, owner may override)* If the spike shows the laptop's own volume keys can't be told apart
  from the Tappy's, fall back to **remap without blocking**: the mapped action fires and the Tappy's
  original key also goes through. Nothing is ever swallowed from another device.
- **README:** Windows section: download/build, SmartScreen note, admin-window limit.

## Left to the builder
Exact hold window (from the spike), tray icon art, settings form layout details, VK name table.
