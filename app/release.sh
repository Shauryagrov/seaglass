#!/bin/bash
# Builds, signs, notarizes and packages Seaglass through the Apple account signed in to Xcode.
# Needs an Apple Developer team ID in app/.team (not in the repository).
# Output: build/Seaglass-release.dmg. Does not touch site/ except through build.sh's local DMG copy.
#   ./release.sh           full release
#   ./release.sh --submit  reuse the existing build/Seaglass.app
#   ./release.sh --collect only wait for an earlier submission, then verify and package
set -euo pipefail
cd "$(dirname "$0")"
TEAM=$(cat .team); MODE=${1:-}
[ -n "$MODE" ] || SIGN_ID= ./build.sh
cd build
AR=Seaglass.xcarchive; N=notarized/Seaglass.app; DMG=Seaglass-release.dmg
if [ "$MODE" != --collect ]; then
  rm -rf "$AR" uploaded; mkdir -p "$AR/Products/Applications"; cp -R Seaglass.app "$AR/Products/Applications/"
  V=$(plutil -extract CFBundleShortVersionString raw Seaglass.app/Contents/Info.plist)
  B=$(plutil -extract CFBundleVersion raw Seaglass.app/Contents/Info.plist)
  H='<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict>'
  echo "$H<key>ArchiveVersion</key><integer>2</integer><key>CreationDate</key><date>$(date -u +%Y-%m-%dT%H:%M:%SZ)</date><key>Name</key><string>Seaglass</string><key>SchemeName</key><string>Seaglass</string><key>ApplicationProperties</key><dict><key>ApplicationPath</key><string>Applications/Seaglass.app</string><key>Architectures</key><array><string>arm64</string><string>x86_64</string></array><key>CFBundleIdentifier</key><string>app.web.seaglass</string><key>CFBundleShortVersionString</key><string>$V</string><key>CFBundleVersion</key><string>$B</string><key>SigningIdentity</key><string>-</string><key>Team</key><string>$TEAM</string></dict></dict></plist>" > "$AR/Info.plist"
  echo "$H<key>method</key><string>developer-id</string><key>destination</key><string>upload</string><key>teamID</key><string>$TEAM</string><key>signingStyle</key><string>automatic</string></dict></plist>" > upload.plist
  plutil -lint "$AR/Info.plist" upload.plist
  xcodebuild -exportArchive -archivePath "$AR" -exportPath uploaded -exportOptionsPlist upload.plist -allowProvisioningUpdates
fi
rm -rf notarized
for _ in $(seq 40); do
  xcodebuild -exportNotarizedApp -archivePath "$AR" -exportPath notarized > notary.log 2>&1 && break
  sleep 10
done
[ -d "$N" ] || { tail -5 notary.log; echo "Not notarized yet. Try ./release.sh --collect later."; exit 1; }
check() { xcrun stapler validate "$1"; codesign --verify --strict "$1"; spctl -a -vv -t exec "$1" 2>&1 | tee spctl.log; grep -q "Notarized Developer ID" spctl.log; }
check "$N"
lipo "$N/Contents/MacOS/Seaglass" -verify_arch arm64 x86_64
"$N/Contents/MacOS/Seaglass" --selftest
rm -rf dmg-release "$DMG"; mkdir dmg-release; ditto "$N" dmg-release/Seaglass.app; ln -s /Applications dmg-release/Applications
hdiutil create -quiet -volname Seaglass -srcfolder dmg-release -format UDZO "$DMG"
hdiutil verify -quiet "$DMG"
MNT=$(mktemp -d); hdiutil attach -quiet -nobrowse -readonly -mountpoint "$MNT" "$DMG"
trap 'hdiutil detach -quiet "$MNT"' EXIT
check "$MNT/Seaglass.app"
shasum "$DMG"; echo "Ready: app/build/$DMG"
