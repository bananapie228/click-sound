#!/bin/bash
# Builds ClickSound.app next to this script.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release

APP=ClickSound.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/ClickSound "$APP/Contents/MacOS/"
cp Info.plist "$APP/Contents/"
mkdir -p "$APP/Contents/Resources"
cp -R Sounds AppIcon.icns "$APP/Contents/Resources/"
IDENTITY="ClickSound Local Signing"
if security find-certificate -c "$IDENTITY" >/dev/null 2>&1; then
    # Stable identity: macOS keeps the Input Monitoring permission across rebuilds.
    codesign --force --entitlements ClickSound.entitlements --sign "$IDENTITY" "$APP"
else
    # Ad-hoc fallback: every rebuild loses the Input Monitoring permission. Run ./setup-signing.sh once to fix.
    codesign --force --entitlements ClickSound.entitlements --sign - "$APP"
fi

echo "Built: $(pwd)/$APP"
