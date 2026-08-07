#!/usr/bin/env bash
# Completely uninstall Murmur and remove every trace it leaves on the system:
# the app bundle, settings, downloaded models, permission grants, and caches.
#
# Use this before a clean reinstall, or to fully remove Murmur.
#
#   ./scripts/uninstall.sh          # asks for confirmation first
#   ./scripts/uninstall.sh --yes    # skip the confirmation prompt
set -euo pipefail

BUNDLE_ID="com.murmur.app"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

ASSUME_YES=0
[ "${1:-}" = "--yes" ] || [ "${1:-}" = "-y" ] && ASSUME_YES=1

echo "This will remove Murmur completely:"
echo "  - the app bundle (Applications and this repo's build folder)"
echo "  - your settings"
echo "  - downloaded Whisper models (can be hundreds of MB)"
echo "  - Microphone and Accessibility permission grants"
echo "  - caches and saved state"
echo ""

if [ "$ASSUME_YES" -ne 1 ]; then
  read -r -p "Continue? [y/N] " reply
  case "$reply" in
    y|Y|yes|YES) ;;
    *) echo "Cancelled."; exit 0 ;;
  esac
fi

echo ""
echo "==> Quitting Murmur if it is running"
pkill -f "Murmur.app/Contents/MacOS/Murmur" 2>/dev/null && echo "   stopped" || echo "   was not running"

echo "==> Removing app bundles"
for app in "/Applications/Murmur.app" "$HOME/Applications/Murmur.app" "$ROOT/build/Murmur.app"; do
  if [ -e "$app" ]; then
    rm -rf "$app"
    echo "   removed $app"
  fi
done
# Also clear the repo build output (dmg, staging, etc).
if [ -d "$ROOT/build" ]; then
  rm -rf "$ROOT/build"
  echo "   removed $ROOT/build"
fi

echo "==> Removing settings (UserDefaults)"
defaults delete "$BUNDLE_ID" 2>/dev/null && echo "   cleared" || echo "   none found"

echo "==> Removing downloaded models and app support data"
SUPPORT="$HOME/Library/Application Support/Murmur"
if [ -d "$SUPPORT" ]; then
  rm -rf "$SUPPORT"
  echo "   removed $SUPPORT"
else
  echo "   none found"
fi

echo "==> Resetting Microphone and Accessibility permissions"
tccutil reset Accessibility "$BUNDLE_ID" 2>/dev/null && echo "   accessibility reset" || echo "   accessibility: nothing to reset"
tccutil reset Microphone "$BUNDLE_ID" 2>/dev/null && echo "   microphone reset" || echo "   microphone: nothing to reset"

echo "==> Removing caches and saved state"
rm -rf "$HOME/Library/Caches/$BUNDLE_ID" 2>/dev/null && echo "   caches removed" || true
rm -rf "$HOME/Library/Saved Application State/${BUNDLE_ID}.savedState" 2>/dev/null && echo "   saved state removed" || true

echo ""
echo "Murmur has been uninstalled."
echo ""
echo "One manual check: open System Settings, Privacy and Security, Accessibility."
echo "If a stale 'Murmur' row is still listed, select it and click the minus button."
echo "Do the same under the Microphone list. This guarantees a clean prompt next time."
echo ""
echo "To reinstall fresh:"
echo "  ./scripts/setup.sh        # build the whisper.cpp binary"
echo "  ./scripts/build_app.sh    # build Murmur.app"
echo "  open build/Murmur.app     # first run onboarding will appear"
