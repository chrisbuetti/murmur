#!/usr/bin/env bash
# Murmur setup: builds the whisper.cpp binary used by the native engine and copies
# it into Resources so the app can bundle it.
#
# You do NOT need this to download models. The app downloads Whisper models itself
# through its onboarding flow and the Engine settings tab. This script only builds
# the transcription binary, which is a compiled dependency.
#
#   ./scripts/setup.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VENDOR="$ROOT/vendor/whisper.cpp"
RES_BIN="$ROOT/Resources"

echo "==> Murmur setup: building the whisper.cpp binary"

# 1. Fetch whisper.cpp
if [ ! -d "$VENDOR" ]; then
  echo "==> Cloning whisper.cpp"
  git clone --depth 1 https://github.com/ggerganov/whisper.cpp "$VENDOR"
else
  echo "==> whisper.cpp already present, pulling latest"
  git -C "$VENDOR" pull --ff-only || true
fi

# 2. Build the whisper-cli binary (Metal enabled on Apple Silicon by default)
echo "==> Building whisper.cpp"
cmake -S "$VENDOR" -B "$VENDOR/build" -DCMAKE_BUILD_TYPE=Release >/dev/null
cmake --build "$VENDOR/build" --config Release -j --target whisper-cli >/dev/null

# 3. Copy the binary into Resources so the app can bundle it
mkdir -p "$RES_BIN"
CLI_PATH="$(find "$VENDOR/build" -name 'whisper-cli' -type f | head -1)"
if [ -z "$CLI_PATH" ]; then
  echo "!! Could not find whisper-cli after build" >&2
  exit 1
fi
cp "$CLI_PATH" "$RES_BIN/whisper-cli"
echo "==> Installed whisper-cli into Resources"

echo ""
echo "Setup complete. Next:"
echo "  swift build            # or open the project in Xcode"
echo ""
echo "On first launch the app walks you through permissions and downloads a model."
echo ""
echo "Optional Python engine:"
echo "  cd python && uv venv .venv && source .venv/bin/activate"
echo "  uv pip install -e \".[whisper,tools,dev]\" && murmur-engine"

