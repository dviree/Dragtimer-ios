#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p Generated smoke
python3 scripts/generate-cues.py Generated/WorkoutCues.wav
python3 scripts/generate-project.py
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
xcrun simctl list devices available --json > "$work/devices.json"
udid="$(python3 - "$work/devices.json" <<'PY'
import json,sys
d=json.load(open(sys.argv[1]))['devices']
devices=[v for runtime, entries in d.items() if 'iOS' in runtime for v in entries if v.get('isAvailable') and 'iPhone' in v['name']]
devices.sort(key=lambda v: ('Pro' in v['name'], v['name']), reverse=True)
if not devices: raise SystemExit('No iPhone simulator available')
print(devices[0]['udid'])
PY
)"
xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b
xcodebuild -project Dragtimer.xcodeproj -scheme Dragtimer -configuration Debug \
  -sdk iphonesimulator -destination "id=$udid" -derivedDataPath "$work/derived" \
  CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO build
app="$work/derived/Build/Products/Debug-iphonesimulator/Dragtimer.app"
test -d "$app/PlugIns/DragtimerLive.appex"
xcrun simctl install "$udid" "$app"
xcrun simctl launch "$udid" se.dviree.dragtimer --live-smoke
sleep 5
xcrun simctl io "$udid" screenshot smoke/in-app.png
xcrun simctl launch "$udid" com.apple.Preferences || true
sleep 5
xcrun simctl io "$udid" screenshot smoke/background.png
xcrun simctl spawn "$udid" log show --last 2m --style compact --predicate 'subsystem == "se.dviree.dragtimer" OR ((process == "chronod" OR process == "liveactivitiesd") AND eventMessage CONTAINS[c] "dragtimer")' > smoke/live.log
cat smoke/live.log
grep -q 'ActivityKit request succeeded' smoke/live.log
