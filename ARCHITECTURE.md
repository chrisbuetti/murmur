# Architecture

Murmur has two cooperating parts: a native macOS client and an optional Python engine. The design goal is a frictionless default experience with an opt in path to a more powerful backend.

## High level

```
  ┌─────────────────────────── macOS (Swift) ───────────────────────────┐
  │                                                                      │
  │  Global hotkey  ->  AudioRecorder  ->  DictationPipeline             │
  │       (CGEvent tap)   (AVAudioEngine)        │                       │
  │                                              │  engine toggle        │
  │                              ┌───────────────┴───────────────┐       │
  │                              ▼                               ▼        │
  │                     WhisperService                    EngineClient    │
  │                    (native whisper.cpp)            (HTTP to sidecar)  │
  │                              │                               │        │
  │                              └──────────────┬────────────────┘        │
  │                                             ▼                         │
  │                        CleanupService  ->  SnippetExpander            │
  │                                             ▼                         │
  │                                        AutoTyper                      │
  │                                  (paste into focused app)             │
  └──────────────────────────────────────────────────────────────────────┘
                                              │ (optional)
                                              ▼
  ┌──────────────────── Python (murmur-engine) ─────────────────────────┐
  │  FastAPI  ->  Transcriber (faster-whisper)  ->  CleanupPipeline      │
  │  /health   /transcribe   /cleanup                                    │
  └──────────────────────────────────────────────────────────────────────┘
```

## The dictation flow

1. **Hotkey.** `HotkeyManager` installs a `CGEvent` tap so it can see key down and key up globally, even when another app is focused. The default binding is holding right Option.
2. **Record.** On key down, `AudioRecorder` captures the mic through `AVAudioEngine` and converts to the 16 kHz mono float32 that whisper expects.
3. **Transcribe.** On key up, `DictationPipeline` sends the samples to one of two backends based on the user's Engine setting:
   - **Native:** `WhisperService` shells out to a bundled `whisper-cli` (whisper.cpp) binary.
   - **Python:** `EngineClient` POSTs the raw float32 bytes to the local FastAPI sidecar running faster-whisper. If the sidecar is not reachable, it silently falls back to native so the user is never stuck.
4. **Clean up.** `CleanupService` polishes the raw transcript. Tiers: off, rules only, local Ollama, or a cloud API with a user supplied key stored in the Keychain.
5. **Snippets.** `SnippetExpander` swaps spoken triggers for canned text.
6. **Type.** `AutoTyper` places the result on the pasteboard and synthesizes Cmd V into the focused app, then restores the previous clipboard.

## Why a Python sidecar instead of embedding Python

Bundling a Python runtime inside a shippable `.app` is heavy and fragile. Keeping Python as a separate, optional HTTP service means:

- End users get a self contained native app with zero Python requirement.
- Power users can run a faster/more accurate engine (faster-whisper) with one command.
- The boundary is a clean, documented HTTP API, which is easy to test and to reason about.

## Python package layout

```
python/
  src/murmur_engine/
    config.py         typed, env driven configuration
    transcriber.py    faster-whisper wrapper (lazy model load)
    cleanup.py        composable text cleanup pipeline
    server.py         FastAPI app (health, transcribe, cleanup)
    __main__.py       uvicorn entry point
    tools/
      batch.py        batch transcription CLI
      benchmark.py    speed (RTF) and accuracy (WER) comparison
  tests/              pytest suite (API stubbed, no model download)
```

The engine is fully typed (mypy strict), linted (ruff), formatted, and tested (pytest), with CI running the matrix across Python 3.10 to 3.12.
