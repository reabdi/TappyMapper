# Why TappyMapper doesn't support Windows

**Short version:** Windows 11 pairs with the BOOX Tappy but can't use its
buttons. Microsoft's Bluetooth LE keyboard driver fails to start for the
Tappy, and Windows won't let any other program read the buttons instead.
No app can fix this, so TappyMapper is macOS only.

If you see **"Driver error"** under the Tappy in *Settings → Bluetooth &
devices*, this is why. Re-pairing, rebooting or updating your Bluetooth
driver won't help.

## Test setup

- Windows 11 Pro 23H2 (build 22631), x64 (Intel i7-8650U)
- Intel Dual Band Wireless-AC 8265 Bluetooth, driver 22.140.0.4, then 22.200.0.2
- Tappy hardware ID `VID&022B54_PID&1600`
- Tested December 2026

## What fails

The Tappy is a Bluetooth Low Energy device. Its button presses arrive only
as HID reports in its HID-over-GATT service (`0x1812`).

- Every GATT service starts on Windows except `0x1812`.
- Its device node, *Bluetooth Low Energy GATT compliant HID device*
  (`hidbthle.inf` 10.0.22621.5840, service `mshidumdf`, UMDF), fails with
  **code 10** (`CM_PROB_FAILED_START`).
- Kernel-PnP event 411 reports `0xC00000E5` (`STATUS_INTERNAL_ERROR`).
  The device's ProblemStatus property is `0xC0110002`.

The Tappy works on macOS and Android, so the hardware is fine. Reviewers
at Neowin and Notebookcheck reported the same "Driver error" on
Windows 11. BOOX doesn't list Windows as supported.

## What was tried (all failed)

| Attempt | Result |
| --- | --- |
| Remove the failed node and rescan | Recreated, fails the same way |
| Update the Intel Bluetooth driver to 22.200.0.2 | No change |
| Unpair, reboot, re-pair | Shows "Connected" briefly, then the same error |
| Subscribe to every non-HID notify characteristic (`FFE1`, `FED8`, `2A19`) while pressing both buttons | No notifications. Buttons go only through HID |
| WinRT `GetCharacteristicsAsync` on `0x1812` | `AccessDenied` |
| Swap the `0x1812` node to the generic `bthleenum.inf` driver | Node starts, but opening it gives error 5 (access denied), even as admin |
| Win32 `BluetoothGATT*` via the whole-device interface | Characteristics are listed, but every read, CCCD write and `RegisterEvent` returns `0x80070001` |

Windows keeps BLE HID services for its own HID driver, so user-mode code
can't read them. We couldn't read the HID report map (`2A4B`) either, so
we don't know what in it makes `hidbthle` fail.

## Tappy GATT layout (for reference)

| Service | Characteristics |
| --- | --- |
| `0x1800` GAP | `2A00`, `2A01` |
| `0x1801` GATT | `2A05` (indicate) |
| `0x180A` Device Info | `2A26`, `2A50` |
| `0x180F` Battery | `2A19` (read/notify) |
| `0xFFE0` vendor | `FFE1` (write-without-response, notify) |
| `0x1812` HID | `2A4A` HID Info, `2A4E` Protocol Mode, `2A4D` Report ×3, `2A4B` Report Map, `2A4C` Control Point |
| `0xFEB3` BOOX | `FED5` (write), `FED7` (write-without-response), `FED8` (read/notify) |

## Possible paths (not pursued)

- **ESP32-S3 bridge:** a small board acts as the BLE HID host for the
  Tappy and shows up to Windows as a USB keyboard.
- **Separate USB Bluetooth dongle** on the WinUSB driver, used by a
  user-space Bluetooth stack (for example Google Bumble), which gets full
  access to `0x1812`.
- **A firmware fix from BOOX.** The real fix belongs there.

Both hardware options need extra hardware for every user, so they're out
of scope. If BOOX ships a firmware fix, Windows support can be
reconsidered.

## Undoing the generic-driver test on a PC

If you followed the driver swap above: uninstall the Tappy's HID node in
Device Manager, then remove and re-pair the Tappy. It returns to the
original "Driver error" state.
