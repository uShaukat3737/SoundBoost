#!/bin/sh
# Builds a universal (Apple Silicon + Intel) build/SoundBoost.app, menu-bar only, ad-hoc signed.
# No Xcode needed: the Command Line Tools are enough.
set -e
cd "$(dirname "$0")/.."
for arch in arm64 x86_64; do
  swift build -c release --product SoundBoostApp --triple "$arch-apple-macosx15.0"
done
APP=build/SoundBoost.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create .build/arm64-apple-macosx/release/SoundBoostApp .build/x86_64-apple-macosx/release/SoundBoostApp \
  -output "$APP/Contents/MacOS/SoundBoost"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
for lproj in Resources/*.lproj; do cp -R "$lproj" "$APP/Contents/Resources/"; done
codesign --force --sign - "$APP"
echo "Built $APP"
