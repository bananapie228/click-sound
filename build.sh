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
cp -R Sounds "$APP/Contents/Resources/"
# Ad-hoc signature: macOS needs a signed bundle to remember the Accessibility permission.
codesign --force --sign - "$APP"

echo "Built: $(pwd)/$APP"
