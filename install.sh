#!/bin/sh
# Builds SoundBoost.app from this cloned repo and installs it into /Applications.
# Built locally, so macOS shows no "Apple could not verify" warning.
set -e
cd "$(dirname "$0")"

if ! xcode-select -p >/dev/null 2>&1; then
  echo "SoundBoost needs Apple's Command Line Tools to build."
  echo "Run:  xcode-select --install"
  echo "Then run ./install.sh again."
  exit 1
fi

echo "Building SoundBoost (the first build takes a few minutes)..."
./scripts/build-app.sh

echo "Installing to /Applications..."
pkill -x SoundBoost 2>/dev/null || true
rm -rf /Applications/SoundBoost.app
cp -R build/SoundBoost.app /Applications/

open /Applications/SoundBoost.app
echo "Done. SoundBoost is running: look for its icon (sliders between two curved lines) in your menu bar."
