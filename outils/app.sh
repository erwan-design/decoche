#!/bin/bash
# Compile GULP · Bureau et en fait une app à double-cliquer : build/GULP Bureau.app (signée localement).
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release 2>&1 | grep -E "error|Build comp" || true
APP="build/GULP Bureau.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/GulpBureau "$APP/Contents/MacOS/GulpBureau"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>GULP Bureau</string>
  <key>CFBundleDisplayName</key><string>GULP Bureau</string>
  <key>CFBundleIdentifier</key><string>me.erwanguillou.GulpBureau</string>
  <key>CFBundleExecutable</key><string>GulpBureau</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
codesign --force -s - "$APP" >/dev/null 2>&1
echo "Prête : $APP"
