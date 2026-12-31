#!/bin/bash
# Builds Refinr, installs it to ~/Applications and opens it.
set -euo pipefail
cd "$(dirname "$0")/.."
APP="$HOME/Applications/Refinr.app"

# Build outside the project: folders synced by iCloud add metadata that breaks signing.
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
./scripts/build-app.sh "$STAGE"

pkill -x Refinr 2>/dev/null && sleep 1 || true
mkdir -p "$HOME/Applications"
rm -rf "$APP"
ditto "$STAGE/Refinr.app" "$APP"
open "$APP"
echo "Refinr is running. Look in the Dock and for the wand in the menu bar."
