#!/bin/bash
# Builds build/TappyMapper.app (release, ad-hoc signed).
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
APP=build/TappyMapper.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/TappyMapper" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"

# App icon
WORK=$(mktemp -d)
swift scripts/make-icon.swift "$WORK/icon.png"
ICONSET="$WORK/AppIcon.iconset"
mkdir "$ICONSET"
for s in 16 32 128 256 512; do
    sips -z $s $s "$WORK/icon.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    sips -z $((s * 2)) $((s * 2)) "$WORK/icon.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$WORK"

# Sign with a stable certificate if there is one, so macOS keeps the permissions across rebuilds:
# SIGN_IDENTITY if set, else a "TappyMapper Local" certificate if it's in the keychain, else ad hoc.
if [ -z "${SIGN_IDENTITY:-}" ] && security find-identity -p codesigning 2>/dev/null | grep -q '"TappyMapper Local"'; then
    SIGN_IDENTITY="TappyMapper Local"
fi
codesign --force --sign "${SIGN_IDENTITY:--}" "$APP"
echo "Signed with: ${SIGN_IDENTITY:-ad hoc}"
echo "Built $APP"
