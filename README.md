# Murmur

Free, local, open source voice to text for macOS. Hold a hotkey, talk, and Murmur transcribes your speech and types it into whatever app you are using. It cleans up filler words and fixes grammar automatically, all on your own machine.

Think of it as a free alternative to paid dictation apps. No subscription, no cloud, no per word limits. Your audio never leaves your Mac unless you explicitly opt into a cloud cleanup model.

## Features

- **Push to talk dictation.** Hold a global hotkey (default: right Option), speak, release, and your words appear in the focused app.
- **Local transcription.** Powered by whisper.cpp running fully offline. Pick your model size (tiny through large) based on speed vs accuracy.
- **AI cleanup.** Removes "um" and "uh", fixes stutters and doubled words, applies punctuation and grammar. Runs locally through Ollama by default, or optionally through a cloud API if you provide a key.
- **Tone control.** Choose formal, casual, or raw (no cleanup) output styles.
- **Custom vocabulary.** Teach Murmur your names, company jargon, and acronyms so it spells them right.
- **Snippets.** Speak a shortcut phrase and expand it into canned text (emails, addresses, bios).
- **Menu bar app.** Lives quietly in your menu bar with a settings window to tweak everything.
- **Privacy first.** Nothing is stored on any server. Audio is processed and discarded.

## Requirements

- macOS 13 or later
- Microphone access
- Accessibility permission (needed to type into other apps)
- For local AI cleanup: [Ollama](https://ollama.com) with a small model pulled (for example `llama3.2:3b`)

## Install

### Download

Grab the latest `.dmg` from the [Releases](../../releases) page, drag Murmur to Applications, and launch it. Grant microphone and accessibility permissions when prompted.

### Build from source

```bash
git clone https://github.com/YOURNAME/murmur.git
cd murmur
./scripts/setup.sh      # builds whisper.cpp and downloads a model
open Murmur.xcodeproj   # or: swift build
```

## How it works

1. You hold the hotkey. Murmur starts recording from your default mic.
2. You release. Recording stops and the audio buffer is sent to whisper.cpp.
3. whisper.cpp returns a raw transcript.
4. The cleanup layer (local LLM or rules based fallback) polishes it.
5. Murmur types the result into the frontmost app via the Accessibility API.

## Configuration

All settings live in the menu bar Settings window:

- Hotkey binding
- Whisper model size and language
- Cleanup mode: off, rules only, local LLM, or cloud API
- Tone preset
- Custom vocabulary list
- Snippets

## License

MIT. See [LICENSE](LICENSE). Use it, fork it, ship it.

## Contributing

Issues and pull requests welcome. This is a community project meant to keep good dictation free for everyone.
