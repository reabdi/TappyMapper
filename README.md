# TappyMapper

A macOS menu-bar app that remaps the buttons on a **BOOX Tappy** page turner.
The Tappy itself has no settings, so TappyMapper takes the Tappy's signals on
the Mac and sends whatever you choose instead. The Tappy is not modified: on a
BOOX tablet it behaves as before.

> **Unofficial.** TappyMapper is an independent project. It is not made, endorsed or
> supported by BOOX / Onyx International. "BOOX" and "Tappy" are their trademarks,
> used here only to say which device this works with.

<p>
  <img src="docs/screenshot-menu.png" alt="TappyMapper menu showing the Tappy connected and each button's shortcut" width="300">
  <img src="docs/screenshot-settings.png" alt="TappyMapper Settings window with button mappings and app rules" width="500">
</p>

Requires macOS 14 or later.

## Platform support

TappyMapper is **macOS only**.

The BOOX Tappy does not work on Windows. Windows 11 pairs with it, but
Microsoft's Bluetooth LE HID driver (`hidbthle`) fails to start for the
Tappy's HID service (Device Manager: code 10, "Driver error"), so the
button presses never reach Windows. Windows also keeps the HID service
for that driver, so no app can read the buttons directly. Reviewers have
reported the same "Driver error", and BOOX does not list Windows as
supported. A Windows version would need extra hardware (for example an
ESP32 bridge), which is out of scope for this project.
See [docs/windows.md](docs/windows.md) for the full investigation.

The Tappy itself works normally with BOOX tablets and other Android devices and with
macOS, so the hardware is fine; the problem is Windows' driver. TappyMapper is only
needed to remap its buttons on a Mac.

## Build and run

You build it yourself from source (see [Signing](#signing) for why there's no download).
You need the Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/reabdi/TappyMapper.git
cd TappyMapper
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

   macOS may not add TappyMapper to the **Input Monitoring** list by itself. If it isn't
   there, click **+** under the list and choose `TappyMapper.app` (or drag it in from Finder),
   then choose **Quit & Reopen** when macOS asks.
2. **Detect Button.** Click it, press a Tappy button, then pick the keycap that's on it
   (✕ ○ ♥ ☕). Repeat for the other button. A button can send more than one signal
   (for example a long press), and each one shows up as its own row.

   <img src="docs/screenshot-detect.png" alt="Detect Button asking which keycap is on the button just pressed" width="400">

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

## Known issues

- On reconnect, the status briefly shows *Not connected* before *Connected*.
- Holding a button sends one press, not repeats.
- Brightness keys may not work as an action.
- Pressing a button again before the previous press is released can confuse
  the released action.
- Every press triggers a UI refresh, even with the Settings window closed.
- If the config file is unreadable, the app starts fresh (keeping the old file
  as `config.json.bak`); if that keeps happening, older settings can be lost.

## Signing

TappyMapper is not signed with a paid Apple Developer ID certificate, so there is no
ready-made download: macOS would block an unsigned app downloaded from the internet.
Building it yourself avoids that, because apps you build on your own Mac aren't quarantined.

The catch: `bundle.sh` signs the app *ad hoc*, and macOS ties Input Monitoring and
Accessibility to the exact build. **After every rebuild, macOS silently stops honouring the
old permissions**, even though the switches in System Settings still look on, and the status
stays at *Waiting for permission*. To fix it, quit TappyMapper, clear the old entries, then
open the new build and allow both again:

```bash
tccutil reset Accessibility io.github.reabdi.TappyMapper
tccutil reset ListenEvent io.github.reabdi.TappyMapper
```

If you rebuild often, sign with a certificate that stays the same: in Keychain Access, choose
**Certificate Assistant → Create a Certificate…**, name it (for example `TappyMapper Local`),
set *Certificate Type* to **Code Signing**. `bundle.sh` uses a certificate with that exact
name automatically (or set `SIGN_IDENTITY` to use another name):

```bash
./scripts/bundle.sh        # prints "Signed with: TappyMapper Local"
```

Permissions then survive rebuilds: grant them once more after the first signed build, and
never again. The certificate is free and only means something on your Mac.

## Development

```bash
swift test                                             # core logic tests
swift run TappyMapper --snapshot /tmp/tappy-shots      # render every screen (light + dark) to PNG
```

Config is stored at `~/Library/Application Support/TappyMapper/config.json`.
If the file is unreadable, the app starts fresh and keeps the old file as `config.json.bak`.

## License

[MIT](LICENSE)
