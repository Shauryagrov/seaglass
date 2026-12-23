#!/bin/bash
# Builds Seaglass.app (Apple silicon + Intel), runs its audio check, and packs a test DMG. Only release.sh makes the one to publish.
set -euo pipefail
cd "$(dirname "$0")"
B=build; A=$B/Seaglass.app; rm -rf "$B"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -parse-as-library -target $arch-apple-macos14.0 Mixer.swift Listener.swift Updater.swift Mark.swift Welcome.swift Main.swift Checks.swift -o $B/$arch &
  pids+=($!)
done
for p in "${pids[@]}"; do wait "$p"; done
lipo -create $B/arm64 $B/x86_64 -output "$A/Contents/MacOS/Seaglass"
cp Resources/* "$A/Contents/Resources/"
cat > "$A/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleName</key><string>Seaglass</string><key>CFBundleIdentifier</key><string>app.web.seaglass</string>
<key>CFBundleExecutable</key><string>Seaglass</string><key>CFBundleIconFile</key><string>AppIcon</string><key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.6</string><key>CFBundleVersion</key><string>9</string>
<key>LSMinimumSystemVersion</key><string>14.0</string><key>LSUIElement</key><true/></dict></plist>
P
if [ -n "${SIGN_ID:-}" ]; then codesign --force --options runtime --timestamp -s "$SIGN_ID" "$A"
else codesign --force --options runtime -s - "$A"; fi
codesign --verify --strict "$A"
"$A/Contents/MacOS/Seaglass" --selftest
D=$B/dmg; mkdir $D; cp -R "$A" $D/; ln -s /Applications $D/Applications
hdiutil create -quiet -volname Seaglass -srcfolder $D -format UDZO "$B/Seaglass.dmg"
ls -lh "$B/Seaglass.dmg"
