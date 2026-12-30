#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
xcrun swiftc -swift-version 5 Shared/WorkoutTimeline.swift Tests/TimelineTests.swift -o "$work/timeline-tests"
"$work/timeline-tests"
mkdir -p Generated
python3 scripts/generate-cues.py Generated/WorkoutCues.wav
python3 Tests/check-cues.py Generated/WorkoutCues.wav
python3 scripts/generate-project.py
xcodebuild -project Dragtimer.xcodeproj -scheme Dragtimer -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$work/derived" \
  CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO build
app=Payload/Dragtimer.app
rm -rf "$app"
rm -f Dragtimer.ipa
mkdir -p Payload
ditto "$work/derived/Build/Products/Release-iphoneos/Dragtimer.app" "$app"
extension="$app/PlugIns/DragtimerLive.appex"
test -x "$extension/DragtimerLive"
python3 Tests/check-cues.py "$app/WorkoutCues.wav"
# Verify Xcode has generated the widget registration metadata and packaged it correctly.
plutil -p "$extension/Info.plist"
codesign --force --sign - --timestamp=none "$extension"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --deep --strict --verbose=2 "$app"
zip -qry Dragtimer.ipa Payload
unzip -t Dragtimer.ipa
