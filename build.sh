#!/bin/bash
# Build Tiler.app, install to /Applications, and launch it.
set -euo pipefail
cd "$(dirname "$0")"
APP=build/Tiler.app
rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -Osize -swift-version 5 -target "$(uname -m)-apple-macos13.0" Sources/*.swift -o "$APP/Contents/MacOS/Tiler"
strip -x "$APP/Contents/MacOS/Tiler"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>site.aviroop.tiler</string>
<key>CFBundleName</key><string>Tiler</string>
<key>CFBundleExecutable</key><string>Tiler</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSUIElement</key><true/>
<key>LSMinimumSystemVersion</key><string>13.0</string>
</dict></plist>
PL
# Ad-hoc sign with a bundle-ID designated requirement so the Accessibility grant survives rebuilds.
codesign --force --sign - -r='designated => identifier "site.aviroop.tiler"' "$APP"
pkill -x Tiler || true
while pgrep -x Tiler >/dev/null; do sleep 0.1; done
rm -rf /Applications/Tiler.app
cp -R "$APP" /Applications/Tiler.app
open /Applications/Tiler.app
