#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
cc test.c -o /tmp/dragtimer-test
/tmp/dragtimer-test
app=Payload/Dragtimer.app
rm -rf "$app"
rm -f Dragtimer.ipa
mkdir -p "$app"
cp Info.plist Icon*.png "$app/"
xcrun --sdk iphoneos clang -isysroot "$(xcrun --sdk iphoneos --show-sdk-path)" \
  -target arm64-apple-ios16.0 -fno-objc-arc -O2 main.m -framework UIKit \
  -framework QuartzCore -framework Foundation -framework AVFoundation \
  -o "$app/Dragtimer"
zip -qr Dragtimer.ipa Payload
unzip -t Dragtimer.ipa
