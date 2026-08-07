#!/usr/bin/env bash
# Wraps build/Murmur.app into a shareable Murmur.dmg with a drag to Applications
# layout. Run build_app.sh first.
#
#   ./scripts/make_dmg.sh
#
# Output: build/Murmur.dmg
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/build/Murmur.app"
DMG="$ROOT/build/Murmur.dmg"
STAGE="$ROOT/build/dmg-stage"

if [ ! -d "$APP" ]; then
  echo "!! $APP not found. Run ./scripts/build_app.sh first." >&2
  exit 1
fi

echo "==> Staging dmg contents"
rm -rf "$STAGE" "$DMG"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/Murmur.app"
ln -s /Applications "$STAGE/Applications"

echo "==> Creating dmg"
hdiutil create \
  -volname "Murmur" \
  -srcfolder "$STAGE" \
  -ov -format UDZO \
  "$DMG" >/dev/null

rm -rf "$STAGE"
echo ""
echo "Built: $DMG"
echo "Users open it, drag Murmur to Applications, and launch. The wizard greets them."
