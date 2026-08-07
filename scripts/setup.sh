#!/usr/bin/env bash
# Murmur setup: builds whisper.cpp and downloads a default model for the native
# transcription engine. Run this once after cloning, before building the app.
#
#   ./scripts/setup.sh            # builds whisper.cpp, downloads the "small" model
#   ./scripts/setup.sh base       # choose a different model size
set -euo pipefail

MODEL="${1:-small}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VENDOR="$ROOT/vendor/whisper.cpp"
RES_MODELS="$ROOT/Resources/models"
RES_BIN="$ROOT/Resources"

echo "==> Murmur setup (model: $MODEL)"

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
mkdir -p "$RES_BIN" "$RES_MODELS"
CLI_PATH="$(find "$VENDOR/build" -name 'whisper-cli' -type f | head -1)"
if [ -z "$CLI_PATH" ]; then
  echo "!! Could not find whisper-cli after build" >&2
  exit 1
fi
cp "$CLI_PATH" "$RES_BIN/whisper-cli"
echo "==> Installed whisper-cli into Resources"

# 4. Download the model
MODEL_FILE="$RES_MODELS/ggml-$MODEL.bin"
if [ ! -f "$MODEL_FILE" ]; then
  echo "==> Downloading ggml-$MODEL model"
  bash "$VENDOR/models/download-ggml-model.sh" "$MODEL" >/dev/null
  # download script drops the file inside the vendor models dir
  cp "$VENDOR/models/ggml-$MODEL.bin" "$MODEL_FILE"
fi
echo "==> Model ready at $MODEL_FILE"

echo ""
echo "Setup complete. Next:"
echo "  swift build            # or open Murmur.xcodeproj"
echo ""
echo "Optional Python engine:"
echo "  cd python && uv venv .venv && source .venv/bin/activate"
echo "  uv pip install -e \".[whisper,tools,dev]\" && murmur-engine"
