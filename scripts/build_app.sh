#!/usr/bin/env bash
# Builds a real, double clickable Murmur.app bundle.
#
# `swift build` alone only produces a bare executable in .build, which does not
# reliably show the onboarding UI and cannot hold Microphone or Accessibility
# permissions (macOS ties those to a bundle identity). This script compiles a
# release build and assembles a proper .app so double clicking launches the app,
# the menu bar icon appears, and the first run wizard pops up.
#
#   ./scripts/build_app.sh
#
# Output: build/Murmur.app
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/build/Murmur.app"
CONTENTS="$APP/Contents"
MACOS="$CONTENTS/MacOS"
RES="$CONTENTS/Resources"

echo "==> Building release binary"
swift build -c release --package-path "$ROOT"
BIN="$(swift build -c release --package-path "$ROOT" --show-bin-path)/Murmur"
if [ ! -f "$BIN" ]; then
  echo "!! Release binary not found at $BIN" >&2
  exit 1
fi

echo "==> Assembling Murmur.app"
rm -rf "$APP"
mkdir -p "$MACOS" "$RES"

# 1. Executable
cp "$BIN" "$MACOS/Murmur"
chmod +x "$MACOS/Murmur"

# 2. Info.plist (defines the bundle id, LSUIElement menu bar mode, and the
#    Microphone / Accessibility usage strings the permission prompts show).
cp "$ROOT/Resources/Info.plist" "$CONTENTS/Info.plist"

# 2b. App icon
if [ -f "$ROOT/Resources/icon/Murmur.icns" ]; then
  cp "$ROOT/Resources/icon/Murmur.icns" "$RES/Murmur.icns"
  echo "==> Bundled app icon"
fi

# 2c. Menu bar glyph (mic + M template image)
if [ -f "$ROOT/Resources/icon/MenuBarIcon.png" ]; then
  cp "$ROOT/Resources/icon/MenuBarIcon.png" "$RES/MenuBarIcon.png"
  [ -f "$ROOT/Resources/icon/MenuBarIcon@2x.png" ] && cp "$ROOT/Resources/icon/MenuBarIcon@2x.png" "$RES/MenuBarIcon@2x.png"
  echo "==> Bundled menu bar icon"
fi

# 3. whisper-cli transcription binary (built by scripts/setup.sh). Optional: the
#    app still launches without it, but native transcription needs it.
if [ -f "$ROOT/Resources/whisper-cli" ]; then
  cp "$ROOT/Resources/whisper-cli" "$RES/whisper-cli"
  chmod +x "$RES/whisper-cli"
  echo "==> Bundled whisper-cli"
else
  echo "!! whisper-cli not found. Run ./scripts/setup.sh first for native transcription."
fi

# 4. Ad hoc code signature so macOS gives the app a stable identity. Real releases
#    should sign with a Developer ID and notarize; ad hoc is enough to launch and
#    to hold permissions locally.
echo "==> Ad hoc signing"
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || \
  echo "!! codesign failed (app will still run; permissions may re-prompt)"

# 5. Relaunch. `open` will not relaunch an already running app, which silently
#    leaves you looking at the old build. So we always quit any running copy
#    first, then open the fresh one, unless --no-launch was passed.
if [ "${1:-}" != "--no-launch" ]; then
  echo "==> Relaunching Murmur"
  pkill -f "Murmur.app/Contents/MacOS/Murmur" 2>/dev/null && sleep 1 || true
  open "$APP"
fi

echo ""
echo "Built and launched: $APP"
echo "Find the microphone icon in your menu bar."
echo "Pass --no-launch to build without launching."
