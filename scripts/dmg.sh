#!/bin/sh
# Builds SoundBoost.app, then packages it as build/SoundBoost.dmg (drag-to-Applications layout).
set -e
cd "$(dirname "$0")/.."
./scripts/build-app.sh
STAGE=$(mktemp -d)
cp -R build/SoundBoost.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f build/SoundBoost.dmg
hdiutil create -volname SoundBoost -srcfolder "$STAGE" -format UDZO -ov build/SoundBoost.dmg
rm -r "$STAGE"
echo "Built build/SoundBoost.dmg"
