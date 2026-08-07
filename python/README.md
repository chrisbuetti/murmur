# murmur-engine

Optional Python transcription sidecar for [Murmur](../README.md), the free local voice to text app for macOS.

This is a small FastAPI service that wraps [faster-whisper](https://github.com/SYSTRAN/faster-whisper) for speech to text, plus a pluggable text cleanup pipeline. The native Swift app talks to it over HTTP only when you opt into the Python engine, so Python is never required for regular users.

It exists for two reasons: to give power users a faster/more accurate engine (faster-whisper on CPU or GPU), and to serve as a clean, tested example of a Python microservice.

## Install

```bash
cd python
uv venv .venv && source .venv/bin/activate
uv pip install -e ".[whisper,tools,dev]"
```

The `whisper` extra pulls in faster-whisper (the real transcription backend). The `tools` extra adds soundfile for the batch/benchmark CLIs. The `dev` extra adds pytest, ruff, and mypy.

## Run the server

```bash
murmur-engine
# or
python -m murmur_engine
```

It binds to `127.0.0.1:8756` by default (configurable via `MURMUR_PORT`). In the Murmur macOS app, choose Engine > Python sidecar and it will route audio here.

## Configuration

All via environment variables:

| Variable | Default | Meaning |
|---|---|---|
| `MURMUR_MODEL` | `small` | faster-whisper model size |
| `MURMUR_DEVICE` | `auto` | `cpu`, `cuda`, or `auto` |
| `MURMUR_COMPUTE_TYPE` | `int8` | CTranslate2 precision |
| `MURMUR_HOST` | `127.0.0.1` | bind address |
| `MURMUR_PORT` | `8756` | bind port |
| `MURMUR_BEAM_SIZE` | `5` | decoding beam width |

## API

- `GET /health` returns status, version, and active model.
- `POST /transcribe?language=en&sample_rate=16000` takes raw little endian float32 PCM bytes in the request body, returns `{ text, language, duration }`.
- `POST /cleanup` takes `{ "text": "..." }`, returns the cleaned text.

## Developer tools

```bash
# Transcribe files from the command line
murmur-transcribe recording.m4a --model small --clean

# Compare model sizes on speed (real time factor) and accuracy (WER)
murmur-benchmark data/ --models tiny base small
```

The benchmark expects a folder of audio files, each with a sibling `.txt` reference transcript (same stem).

## Development

```bash
pytest            # run the test suite
ruff check .      # lint
mypy src          # type check
```
