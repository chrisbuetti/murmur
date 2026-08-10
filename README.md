<div align="center">

<img src="docs/assets/logo.png" alt="Murmur" width="128" height="128" />

# Murmur

### Free, local, open source voice to text for macOS

Hold a key. Talk. Your words appear in whatever app you are using, cleaned up and ready.

No subscription. No cloud. No word limits. Your audio never leaves your Mac.

<br />

[![License: MIT](https://img.shields.io/badge/License-MIT-5C57A6.svg?style=flat-square)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-macOS%2013%2B-1B1C22?style=flat-square&logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-5.9-F05138?style=flat-square&logo=swift&logoColor=white)](https://swift.org)
[![Whisper](https://img.shields.io/badge/powered%20by-whisper.cpp-3E9E55?style=flat-square)](https://github.com/ggerganov/whisper.cpp)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-5C57A6.svg?style=flat-square)](#contributing)

<br />

[**Features**](#features) · [**Install**](#install) · [**How it works**](#how-it-works) · [**Configuration**](#configuration) · [**FAQ**](#faq)

</div>

<br />

<div align="center">
  <img src="docs/assets/settings-general.png" alt="Murmur settings window" width="820" />
</div>

<br />

---

## What is Murmur

Murmur is a push to talk dictation app for macOS. You hold a global hotkey (Right Shift by default), speak, and release. Murmur records your voice, transcribes it locally with Whisper, cleans up the filler words and stutters, and types the finished text into whatever application is focused: your editor, a chat window, an email, a text field, anything.

It is built to be a free, private, open source stand in for commercial dictation tools like Wispr Flow. Everything runs on your own machine by default. Nothing is uploaded, stored, or sold.

<table>
<tr>
<td width="33%" valign="top">

### 🔒 Private by default
Transcription runs offline with whisper.cpp. Audio is processed in memory and discarded. Nothing touches a server.

</td>
<td width="33%" valign="top">

### ⚡ Push to talk
Hold a hotkey, speak, release. The cleaned up text is typed straight into the app you are already in.

</td>
<td width="33%" valign="top">

### 🆓 Free forever
No subscription, no word cap, no account. MIT licensed. Fork it, ship it, make it yours.

</td>
</tr>
</table>

---

## Why it exists

Good dictation should not cost a monthly subscription, and it should not require shipping your voice to someone else's servers. Whisper is excellent and runs comfortably on a modern Mac. Murmur wraps it in the ergonomics that make dictation actually usable day to day: a global hotkey, automatic typing into any app, and a cleanup pass so what lands on screen reads like writing instead of a raw transcript.

---

## Features

- **Push to talk dictation.** Hold a hotkey, speak, release. Text appears in the focused app.
- **Click to record.** No key needed. Click to start, click again to stop. Handy over screen sharing or remote desktop where the push to talk key does not forward to your Mac.
- **Fully local transcription.** Powered by [whisper.cpp](https://github.com/ggerganov/whisper.cpp) running offline. Pick your model size (tiny through large v3) to trade speed against accuracy.
- **AI cleanup, four ways.** Remove "um" and "uh", collapse doubled words, fix punctuation and grammar:
  - **Off:** type the raw transcript verbatim.
  - **Rules:** fast, offline regex cleanup. No model needed.
  - **Local LLM:** route through [Ollama](https://ollama.com) on your machine for a real rewrite.
  - **Cloud API:** optionally use OpenAI or Anthropic with your own key (stored in the macOS Keychain, never on disk in plain text).
- **Tone control.** Raw, casual, or formal output styles.
- **Custom vocabulary.** Teach Murmur your names, jargon, and acronyms so they are spelled correctly.
- **Snippets.** Say a trigger phrase and expand it into canned text (emails, addresses, bios).
- **Menu bar app.** Lives quietly in the menu bar with a tabbed settings window.
- **Guided setup, no terminal.** First launch onboarding grants permissions and downloads a model with a progress bar. In app model management lets you add or remove models any time.
- **Optional Python engine.** Flip a switch to route transcription through a local [faster-whisper](https://github.com/SYSTRAN/faster-whisper) FastAPI service for more speed and accuracy. Falls back to native automatically if it is not running.
- **Privacy first.** Audio is processed in memory and discarded. Nothing is stored on any server.

---

## How it works

<div align="center">

```mermaid
flowchart LR
    A[Hold hotkey] --> B[Record mic 16kHz mono]
    B --> C{Engine}
    C -->|native| D[whisper.cpp]
    C -->|optional| E[faster-whisper sidecar]
    D --> F[Cleanup]
    E --> F
    F --> G[Expand snippets]
    G --> H[Paste into focused app]
```

</div>

1. **Hotkey.** A `CGEvent` tap watches for your dictation key globally, even while another app is focused. Default binding: hold Right Shift.
2. **Record.** On key down, `AVAudioEngine` captures the microphone and converts it to the 16 kHz mono float32 audio Whisper expects.
3. **Transcribe.** On key up, the audio goes to your chosen engine (native whisper.cpp, or the optional Python sidecar).
4. **Clean up.** The raw transcript passes through the cleanup tier you selected.
5. **Expand snippets.** Spoken triggers are swapped for their canned text.
6. **Type.** The result is placed on the pasteboard and pasted into the focused app via a synthesized Cmd V, then your previous clipboard is restored.

---

## Architecture

Murmur is two cooperating parts: a native Swift client and an optional Python engine. The default experience is 100 percent native with zero Python required. Power users can opt into the Python backend for a faster, more accurate engine.

```
  macOS (Swift)
  Global hotkey  ->  AudioRecorder  ->  DictationPipeline
                                             |  engine toggle
                          +------------------+------------------+
                          v                                     v
                  WhisperService                          EngineClient
                 (native whisper.cpp)                 (HTTP to Python sidecar)
                          |                                     |
                          +------------------+------------------+
                                             v
                       CleanupService  ->  SnippetExpander  ->  AutoTyper
                                                              (paste into app)

  Python (murmur-engine, optional)
  FastAPI  ->  Transcriber (faster-whisper)  ->  CleanupPipeline
  routes: /health  /transcribe  /cleanup
```

Full detail, including the reasoning behind the sidecar split, is in [ARCHITECTURE.md](ARCHITECTURE.md).

---

## Requirements

- macOS 13 (Ventura) or later
- Xcode command line tools (for `swift build`) or Xcode
- `cmake` (to build whisper.cpp): `brew install cmake`
- Microphone access and Accessibility permission (needed to type into other apps)
- For the local LLM cleanup option: [Ollama](https://ollama.com) with a small model pulled, for example `ollama pull llama3.2:3b`
- For the optional Python engine: Python 3.10+ and [uv](https://github.com/astral-sh/uv) (or pip)

---

## Install

### Download the app

Grab the latest **Murmur.dmg** from the [Releases page](https://github.com/chrisbuetti/murmur/releases/latest), open it, and drag Murmur to Applications.

#### Important: macOS will block it on first open (and how to fix it in 5 seconds)

Murmur is a free, open source app, so it is **not notarized by Apple** (notarization requires a paid Apple Developer account, which this project does not have). Because of that, when anyone downloads Murmur, macOS shows a warning like **"Apple could not verify Murmur is free of malware"** and only offers **Move to Trash** or **Done**. This is normal for unsigned apps. It does not mean anything is wrong with Murmur, and you only have to clear it once.

**Easiest fix (recommended, works on every macOS version):** after dragging Murmur to Applications, open the **Terminal** app and paste this one line, then press Return:

```bash
xattr -dr com.apple.quarantine /Applications/Murmur.app
```

That removes the "downloaded from the internet" flag. Now open Murmur normally (double click) and it launches with no warning.

<details>
<summary>Prefer not to use Terminal? Use "Open Anyway" instead</summary>

On recent macOS (Sequoia and later), the old "right click and choose Open" trick no longer appears on that first dialog. Do this instead:

1. Double click Murmur so the warning appears, then click **Done** (not Move to Trash).
2. Open **System Settings > Privacy & Security**.
3. Scroll to the bottom. You will see a line that says **"Murmur was blocked to protect your Mac."** Click **Open Anyway** next to it.
4. Confirm with **Open Anyway** again, and enter your password or Touch ID if asked.

macOS remembers the choice, so you only do this once.

</details>

Prefer to build it yourself instead? Read on.

### First run is UI based

Murmur has a guided onboarding flow. On first launch it walks you through everything with a point and click wizard, no terminal required:

1. **Welcome** screen.
2. **Microphone** permission, with a button that triggers the system prompt and a live status checkmark.
3. **Accessibility** permission, with a button that opens the right System Settings pane. The window watches for you toggling Murmur on and updates automatically.
4. **Model download.** Pick a Whisper model and download it with a progress bar, straight from the app. Nothing to install by hand.
5. **Done.** You are ready to dictate.

You can add, switch, or remove models any time later from **Settings > Engine > Manage models**, again all in the UI with download progress and a remove button per model.

### Build from source

```bash
git clone https://github.com/chrisbuetti/murmur.git
cd murmur

# 1. Build the whisper.cpp transcription binary (needs cmake: brew install cmake).
#    This does NOT download models; the app does that itself in the UI.
./scripts/setup.sh

# 2. Build a real, double clickable Murmur.app bundle.
./scripts/build_app.sh          # outputs build/Murmur.app

# 3. Launch it. On first run the onboarding wizard appears.
open build/Murmur.app
```

Double clicking `build/Murmur.app` (or opening it as above) launches the app, shows the menu bar icon, and pops up the first run wizard that grants permissions and downloads a model. Models are stored in `~/Library/Application Support/Murmur/models`.

#### Persistent permissions across rebuilds

macOS ties Accessibility and Microphone grants to a code signing identity. If you rebuild often, run this once to create a stable self signed identity so your grants survive rebuilds:

```bash
./scripts/make_signing_cert.sh   # asks for your password once
```

After that, `./scripts/build_app.sh` signs every build with the same identity, so you grant permissions a single time.

To make a shareable disk image for other people:

```bash
./scripts/make_dmg.sh           # outputs build/Murmur.dmg
```

> **Note on `swift build`:** running `swift build` on its own only produces a bare executable under `.build/`. That is fine as a quick compile check, but it does not reliably show the onboarding UI and cannot hold Microphone or Accessibility permissions, because macOS ties those to a real app bundle identity. Always use `./scripts/build_app.sh` to get a working app.

### Optional Python engine

```bash
cd python
uv venv .venv && source .venv/bin/activate
uv pip install -e ".[whisper,tools,dev]"
murmur-engine               # starts the sidecar on 127.0.0.1:8756
```

Then in Murmur: **Settings > Engine > Python sidecar (faster-whisper)**. If the sidecar is not running, Murmur automatically falls back to the native engine so you are never stuck.

### Uninstall

To remove Murmur completely (app, settings, downloaded models, permission grants, and caches):

```bash
./scripts/uninstall.sh          # asks for confirmation
./scripts/uninstall.sh --yes    # skip the prompt
```

This is also the clean way to reset before a fresh reinstall. After it runs, if a stale "Murmur" row remains in System Settings, Privacy and Security, Accessibility or Microphone, select it and click the minus button.

---

## Configuration

Everything lives in the menu bar Settings window:

| Tab | What you control |
|---|---|
| **General** | Hotkey binding, click to record, start/stop sounds, permission reminders |
| **Engine** | Native vs Python engine, Whisper model size, language |
| **Cleanup** | Cleanup mode (off / rules / local LLM / cloud), tone, Ollama model, cloud provider and key |
| **Vocabulary** | Words, names, and acronyms to spell correctly |
| **Snippets** | Spoken triggers and the text they expand into |

Settings persist in `UserDefaults`. Cloud API keys are stored in the macOS Keychain.

### Whisper model sizes

| Model | Size on disk | Notes |
|---|---|---|
| tiny | ~75 MB | Fastest, fine for clean English |
| base | ~145 MB | A step up |
| small | ~500 MB | Balanced default |
| medium | ~1.5 GB | More accurate |
| large v3 | ~3 GB | Best quality, heaviest |

---

## The Python engine (murmur-engine)

The optional sidecar is a proper, standalone Python package. It exists so power users get a faster and more accurate engine, and so the transcription logic has a clean, testable home separate from the UI.

It exposes a small HTTP API:

- `GET /health` returns status, version, and the active model.
- `POST /transcribe?language=en&sample_rate=16000` takes raw little endian float32 PCM in the request body and returns `{ text, language, duration }`. Sending raw bytes (not base64) keeps latency low.
- `POST /cleanup` takes `{ "text": "..." }` and returns the cleaned text.

Configuration is environment driven:

| Variable | Default | Meaning |
|---|---|---|
| `MURMUR_MODEL` | `small` | faster-whisper model size |
| `MURMUR_DEVICE` | `auto` | `cpu`, `cuda`, or `auto` |
| `MURMUR_COMPUTE_TYPE` | `int8` | CTranslate2 precision |
| `MURMUR_HOST` | `127.0.0.1` | bind address |
| `MURMUR_PORT` | `8756` | bind port (must match the Swift client) |
| `MURMUR_BEAM_SIZE` | `5` | decoding beam width |

The package is fully typed (mypy strict), linted and formatted (ruff), and tested (pytest, with the API stubbed so the suite needs no model download). GitHub Actions runs the full matrix across Python 3.10, 3.11, and 3.12. See [python/README.md](python/README.md) for details.

---

## Developer tools

Two command line tools ship with the Python package (they never ship inside the `.app`):

```bash
# Batch transcribe audio files
murmur-transcribe recording.m4a --model small --clean
murmur-transcribe *.wav --language en --out transcripts/

# Compare model sizes on speed (real time factor) and accuracy (word error rate)
murmur-benchmark data/ --models tiny base small
```

The benchmark expects a folder of audio files, each with a sibling `.txt` reference transcript sharing the same stem. It prints a table of real time factor (processing time over audio duration; lower is faster) and word error rate (lower is more accurate) so you can pick the right model for your hardware.

---

## Permissions and privacy

- **Microphone.** Used only while you hold the hotkey. Audio is buffered in memory and discarded after transcription.
- **Accessibility.** Required so Murmur can type into other apps. This is the same permission text expanders and clipboard tools use.
- **No telemetry.** After setup, Murmur makes no network calls unless you download a model (from Hugging Face), use a local Ollama server, or choose a cloud cleanup provider. With cloud cleanup, only the transcript text (never audio) goes to the provider you selected, using your own key.
- **Keys stay local.** Cloud API keys live in the macOS Keychain.

---

## Project layout

```
murmur/
  Package.swift                 Swift Package manifest
  Resources/
    Info.plist                  menu bar app config, permission strings
    icon/                       app + menu bar icons
    models/                     whisper.cpp model(s), created by setup.sh
  Sources/Murmur/
    MurmurApp.swift             app entry (SwiftUI Settings scene)
    AppDelegate.swift           menu bar item, wiring, permissions
    Core/
      AudioRecorder.swift       mic capture -> 16 kHz mono float32
      HotkeyManager.swift       global push to talk via CGEvent tap
      DictationPipeline.swift   orchestrates the whole flow
      AutoTyper.swift           paste into the focused app
      SnippetExpander.swift     spoken trigger -> canned text
    Services/
      WhisperService.swift      native whisper.cpp transcription
      EngineClient.swift        HTTP client for the Python sidecar
      CleanupService.swift      rules / Ollama / cloud cleanup
      KeychainStore.swift       cloud API keys in the Keychain
      ModelManager.swift        download / install / remove models (with progress)
      PermissionsManager.swift  live mic + accessibility status and requests
    Models/
      Settings.swift            persisted user settings
    UI/
      SettingsView.swift        tabbed SwiftUI settings window
      OnboardingView.swift      first launch setup wizard
      Theme.swift               warm paper palette + type scale
  python/
    pyproject.toml              packaging, ruff, mypy, pytest config
    src/murmur_engine/          the FastAPI engine + tools
    tests/                      pytest suite
  scripts/
    setup.sh                    build whisper.cpp + download a model
    build_app.sh                assemble and sign Murmur.app
    make_signing_cert.sh        stable self signed identity (persistent grants)
    make_dmg.sh                 shareable disk image
    uninstall.sh                full removal
  docs/assets/                  logo + screenshots
  .github/workflows/python.yml  CI: ruff, mypy, pytest across 3.10 to 3.12
  ARCHITECTURE.md               deeper design writeup
```

---

## Roadmap

- [x] Guided first launch onboarding (permissions + model download, no terminal)
- [x] In app model management with download progress
- [x] Click to record mode for screen sharing and remote desktop
- [x] Warm sidebar settings redesign
- [ ] Notarized `.dmg` on the Releases page
- [ ] Recording HUD overlay (waveform while you speak)
- [ ] Per app style profiles (formal in email, casual in chat)
- [ ] Streaming transcription for near instant output
- [ ] Link libwhisper directly instead of shelling out to the CLI
- [ ] Bundle and auto launch the Python engine as an opt in helper

---

## Contributing

Issues and pull requests welcome. This is a community project meant to keep good dictation free for everyone. For the Python engine, please keep the suite green:

```bash
cd python
pytest && ruff check . && ruff format --check . && mypy src
```

---

## FAQ

<details>
<summary><strong>Does my audio go to the cloud?</strong></summary>

No. Transcription is local by default. The only optional network call is the cloud cleanup mode, which sends transcript text (never audio) to a provider using your own key.
</details>

<details>
<summary><strong>Do I need Python?</strong></summary>

No. The app is fully native. Python is an optional engine for people who want faster-whisper.
</details>

<details>
<summary><strong>Which model should I use?</strong></summary>

Start with `small`. Move to `medium` or `large v3` if you need better accuracy on accents or messy audio, or drop to `tiny`/`base` if you want maximum speed on clean English.
</details>

<details>
<summary><strong>Why does it need Accessibility permission?</strong></summary>

To type the transcribed text into whatever app you are focused on. Without it, Murmur can transcribe but cannot insert the result.
</details>

<details>
<summary><strong>It typed nothing.</strong></summary>

Make sure both Microphone and Accessibility permissions are granted, and that you held the hotkey for at least half a second. Very short taps are ignored on purpose. If you rebuilt the app, re grant Accessibility (or run `./scripts/make_signing_cert.sh` once so grants persist).
</details>

---

## License

<div align="center">

MIT. See [LICENSE](LICENSE). Use it, fork it, ship it.

<br />

**Made for everyone who thinks good dictation should be free.**

<sub>Built with <a href="https://github.com/ggerganov/whisper.cpp">whisper.cpp</a> · <a href="https://github.com/SYSTRAN/faster-whisper">faster-whisper</a> · <a href="https://swift.org">Swift</a> · <a href="https://ollama.com">Ollama</a></sub>

</div>
