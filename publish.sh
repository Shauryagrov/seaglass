#!/bin/bash
# Puts the site online, with the newest signed app if release.sh made one.
#   ./publish.sh "What changed"   new app release: also tells installed copies about it
#   ./publish.sh                  site changes only
set -euo pipefail
cd "$(dirname "$0")"
U=https://seaglasskeys.web.app; DMG=app/build/Seaglass-release.dmg; T=$(mktemp -d)
if [ $# -gt 0 ]; then
  hdiutil attach -quiet -nobrowse -readonly -mountpoint "$T" "$DMG"; trap 'hdiutil detach -quiet "$T" 2>/dev/null || true' EXIT
  A="$T/Seaglass.app"
  codesign --verify --strict "$A"; spctl -a -vv -t exec "$A" 2>&1 | grep -q 'Notarized Developer ID' || { echo "Not approved by Apple. Stopping."; exit 1; }
  V=$(plutil -extract CFBundleShortVersionString raw "$A/Contents/Info.plist"); B=$(plutil -extract CFBundleVersion raw "$A/Contents/Info.plist")
  hdiutil detach -quiet "$T"
  cp "$DMG" site/Seaglass.dmg
  python3 -c 'import json,sys; json.dump({"version":sys.argv[1],"build":int(sys.argv[2]),"notes":sys.argv[3]},open("site/version.json","w"))' "$V" "$B" "$1"
  sed -i '' -E "s/v[0-9]+\.[0-9]+\. Free\./v$V. Free./" site/index.html
fi
node --check site/app.js
# New file contents get a new address, so browsers never mix old and new.
python3 - <<'P'
import re,hashlib
h=open('site/index.html').read()
for f in ('style.css','app.js'):
    h,n=re.subn(re.escape(f)+r'\?v=[0-9a-f]+',f+'?v='+hashlib.sha1(open('site/'+f,'rb').read()).hexdigest()[:8],h); assert n==1
open('site/index.html','w').write(h)
P
firebase deploy --only hosting --project communally-a4cb3 2>&1 | grep -E 'Deploy complete|Error'
D=$(mktemp -d)
chk(){ for _ in 1 2 3 4 5 6; do curl -s "$U/$2" -o "$D/$1"; cmp -s "$D/$1" "site/$1" && { echo "$1 live = local"; return; }; sleep 3; done; echo "$1 DIFFERS"; }
chk index.html "" & chk style.css "$(grep -oE 'style.css\?v=[0-9a-f]+' site/index.html)" & chk app.js "$(grep -oE 'app.js\?v=[0-9a-f]+' site/index.html)" & chk Seaglass.dmg Seaglass.dmg & chk version.json version.json & wait
