#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
xcrun swiftc -swift-version 5 Shared/WorkoutTimeline.swift Tests/TimelineTests.swift -o "$work/timeline-tests"
"$work/timeline-tests"
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
target=arm64-apple-ios16.2
app=Payload/Dragtimer.app
extension="$app/PlugIns/DragtimerLive.appex"
rm -rf "$app"
rm -f Dragtimer.ipa
mkdir -p "$extension"
cp Info.plist Icon*.png "$app/"
cp LiveActivity/Info.plist "$extension/Info.plist"
python3 scripts/generate-cues.py "$app/WorkoutCues.wav"

xcrun --sdk iphoneos swiftc -swift-version 5 -target "$target" -sdk "$sdk" -O -parse-as-library \
  -module-name Dragtimer Shared/WorkoutTimeline.swift Shared/WorkoutAttributes.swift App/*.swift \
  -framework SwiftUI -framework UIKit -framework ActivityKit -framework AVFoundation -framework UserNotifications \
  -o "$app/Dragtimer"
xcrun --sdk iphoneos swiftc -swift-version 5 -target "$target" -sdk "$sdk" -O -parse-as-library -application-extension \
  -module-name DragtimerLive Shared/WorkoutTimeline.swift Shared/WorkoutAttributes.swift LiveActivity/DragtimerLive.swift \
  -framework SwiftUI -framework WidgetKit -framework ActivityKit \
  -o "$extension/DragtimerLive"

codesign --force --sign - --timestamp=none "$extension"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --deep --strict --verbose=2 "$app"
zip -qry Dragtimer.ipa Payload
unzip -t Dragtimer.ipa
