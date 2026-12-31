#!/bin/bash
# Builds and signs Refinr.app in the given folder. Used by run.sh and release.sh.
# Usage: build-app.sh <folder> [swift build options]
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$1"
shift
NAME="Refinr Local Signing"

# The first match's fingerprint, because the certificate is self-signed and not "trusted".
IDENTITY="$(security find-identity -p codesigning | awk -v n="\"$NAME\"" 'index($0, n) {print $2; exit}')"
if [ -z "$IDENTITY" ]; then
    echo "No signing certificate yet. Run ./scripts/setup-signing.sh first." >&2
    exit 1
fi

swift build -c release "$@"
BIN="$(swift build -c release "$@" --show-bin-path)/Refinr"

APP="$OUT/Refinr.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Refinr"
# Debug information includes this Mac's username and folder names.
strip -S -x "$APP/Contents/MacOS/Refinr"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# The app icon comes from one square image, ideally 1024 x 1024.
if [ -f Resources/AppIcon.png ]; then
    ICONS="$(mktemp -d)/AppIcon.iconset"
    mkdir "$ICONS"
    for SIZE in 16 32 128 256 512; do
        sips -z $SIZE $SIZE Resources/AppIcon.png --out "$ICONS/icon_${SIZE}x${SIZE}.png" >/dev/null
        sips -z $((SIZE * 2)) $((SIZE * 2)) Resources/AppIcon.png --out "$ICONS/icon_${SIZE}x${SIZE}@2x.png" >/dev/null
    done
    iconutil -c icns "$ICONS" -o "$APP/Contents/Resources/AppIcon.icns"
    rm -rf "$(dirname "$ICONS")"
else
    echo "No Resources/AppIcon.png yet, so Refinr will have a blank icon." >&2
fi
xattr -cr "$APP"
codesign --force --options runtime --sign "$IDENTITY" "$APP"
codesign --verify --strict "$APP"
