# TappyMapper

A macOS menu-bar app that remaps the buttons on a **BOOX Tappy** page turner.
The Tappy itself has no settings, so TappyMapper takes the Tappy's signals on
the Mac and sends whatever you choose instead. The Tappy is not modified: on a
BOOX tablet it behaves as before.

## Build and run

```bash
./scripts/bundle.sh
open build/TappyMapper.app
```

The app lives in the menu bar (hand icon); it has no Dock icon.
Optional: move `build/TappyMapper.app` into `/Applications`.

## First run

1. **Permissions.** Open Settings… from the menu-bar icon and allow:
   - **Input Monitoring** to read the Tappy's buttons.
   - **Accessibility** to send the keys you choose.

   Until both are on, TappyMapper leaves the Tappy alone, so it keeps working as usual.
   The status changes to *Connected* within a couple of seconds of granting them.
2. **Detect Button.** Click it, press a Tappy button, then pick the keycap that's on it
   (✕ ○ ♥ ☕). Repeat for the other button. A button can send more than one signal
   (for example a long press), and each one shows up as its own row.
3. **Choose actions.** Each row's menu offers:
   - Original: what the Tappy normally sends.
   - Do Nothing.
   - Record Shortcut…: any key or combo, such as ⌘→.
   - Media Key: volume, play/pause, track, or brightness.
4. **App Rules** (optional). Click **+** in the sidebar to make the buttons act
   differently in one app, for example Page Down in Preview but ⌘→ in Keynote.

Quit TappyMapper to give the Tappy back to macOS with its factory behaviour.

## Limits

- A button that only sends a *screen tap* (the Tappy's touchscreen mode) can't be remapped:
  macOS ignores touch input. Detect Button tells you when this happens.
- Mac only; nothing is written to the Tappy.
- macOS won't let an ordinary app take exclusive control of a keyboard-type device, so
  TappyMapper remaps the Tappy's own keys (for the Tappy only, with `hidutil`) to spare keys
  F13 and F16–F20 and hides those keys from apps. While TappyMapper runs, those keys on any
  other keyboard are hidden too. Quitting clears the remap.
- Each rebuild gets a new ad-hoc signature, so macOS asks for both permissions again
  (remove the old TappyMapper entries first).

## Development

```bash
swift test                                             # core logic tests
swift run TappyMapper --snapshot /tmp/tappy-shots      # render every screen (light + dark) to PNG
```

Config is stored at `~/Library/Application Support/TappyMapper/config.json`.
If the file is unreadable, the app starts fresh and keeps the old file as `config.json.bak`.
