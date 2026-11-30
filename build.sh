#!/bin/bash
# Builds ClickSound.app next to this script.
set -euo pipefail
cd "$(dirname "$0")"

# Universal binary: runs on Apple Silicon and Intel Macs.
for arch in arm64 x86_64; do
    swift build -c release --triple "$arch-apple-macosx13.0"
done

APP=ClickSound.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
lipo -create -output "$APP/Contents/MacOS/ClickSound" \
    .build/arm64-apple-macosx/release/ClickSound .build/x86_64-apple-macosx/release/ClickSound
cp Info.plist "$APP/Contents/"
mkdir -p "$APP/Contents/Resources"
cp -R Sounds AppIcon.icns "$APP/Contents/Resources/"
IDENTITY="ClickSound Local Signing"
if security find-certificate -c "$IDENTITY" >/dev/null 2>&1; then
    # Stable identity: macOS keeps the Input Monitoring permission across rebuilds.
    codesign --force --options runtime --entitlements ClickSound.entitlements --sign "$IDENTITY" "$APP"
else
    # Ad-hoc fallback: every rebuild loses the Input Monitoring permission. Run ./setup-signing.sh once to fix.
    codesign --force --options runtime --entitlements ClickSound.entitlements --sign - "$APP"
fi

echo "Built: $(pwd)/$APP"
