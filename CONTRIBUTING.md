# Contributing to TappyMapper

Thanks for your interest! Bug reports, fixes and small improvements are welcome.

## Scope

- **macOS only.** Windows can't be supported in software; see [docs/windows.md](docs/windows.md).
- **Nothing is written to the Tappy.** TappyMapper changes only what the Mac does with its buttons.
- Larger changes (new devices, new kinds of actions): please open an issue first so we can agree on the approach.

## Build and test

You need macOS 14 or later and the Xcode Command Line Tools.

```bash
swift test                                             # core logic tests
./scripts/bundle.sh                                    # build build/TappyMapper.app
swift run TappyMapper --snapshot /tmp/tappy-shots      # render every screen (light + dark) to PNG
```

After a rebuild, macOS may stop honouring the app's permissions. See [Signing](README.md#signing)
in the README for the fix, or to set up a local certificate so permissions survive rebuilds.

## Code layout

- `Sources/TappyCore`: pure logic (models, HID decoding, mapping, config). No AppKit or IOKit here,
  so it stays easy to test. New logic belongs here, with tests in `Tests/TappyCoreTests`.
- `Sources/TappyMapper`: the app: HID access, the `hidutil` remap, the event tap, event output,
  permissions and the SwiftUI views.

## Pull requests

- Keep each pull request to one change, and explain the why in the description.
- `swift test` must pass; CI runs it and `scripts/bundle.sh` on every pull request.
- For UI changes, include before and after screenshots (the `--snapshot` command helps).
- If you've tested with a real Tappy, say which buttons and macOS version.

By contributing, you agree that your contributions are licensed under the [MIT License](LICENSE).
