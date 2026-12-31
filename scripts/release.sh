#!/bin/bash
# Makes dist/Refinr-<version>.dmg, for both Apple silicon and Intel Macs.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
DMG="dist/Refinr-$VERSION.dmg"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
./scripts/build-app.sh "$STAGE" --arch arm64 --arch x86_64

# People drag Refinr onto this shortcut to install it.
ln -s /Applications "$STAGE/Applications"
mkdir -p dist
hdiutil create -volname Refinr -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov -quiet "$DMG"
echo "Made $DMG"
shasum -a 256 "$DMG"
