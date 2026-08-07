"""Batch transcription CLI.

Transcribe one or more audio files from the command line, useful for testing model
quality outside the app. Reads any format ffmpeg/soundfile can decode, resamples to
16 kHz mono, and prints (or writes) the transcript.

Usage:
    murmur-transcribe path/to/audio.wav
    murmur-transcribe *.m4a --model small --language en --out transcripts/
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

import numpy as np

from murmur_engine.cleanup import CleanupPipeline
from murmur_engine.config import EngineConfig
from murmur_engine.transcriber import Transcriber


def load_audio_16k_mono(path: Path) -> np.ndarray:
    """Load any audio file as 16 kHz mono float32 using soundfile + resampling."""
    import soundfile as sf  # optional dep, only needed for this tool

    data, sr = sf.read(str(path), dtype="float32", always_2d=True)
    mono = data.mean(axis=1)
    if sr != 16_000:
        # Simple linear resample keeps the tool dependency light.
        duration = mono.shape[0] / sr
        target_len = int(duration * 16_000)
        xp = np.linspace(0.0, 1.0, num=mono.shape[0])
        x = np.linspace(0.0, 1.0, num=target_len)
        mono = np.interp(x, xp, mono).astype(np.float32)
    result: np.ndarray = np.ascontiguousarray(mono, dtype=np.float32)
    return result


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Batch transcribe audio files with Murmur.")
    parser.add_argument("files", nargs="+", type=Path, help="Audio files to transcribe.")
    parser.add_argument("--model", default="small", help="Whisper model size.")
    parser.add_argument("--language", default="auto", help="Language code or 'auto'.")
    parser.add_argument("--clean", action="store_true", help="Apply the rules cleanup pass.")
    parser.add_argument("--out", type=Path, default=None, help="Directory to write .txt files.")
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    config = EngineConfig.from_env()
    config = EngineConfig(**{**config.__dict__, "model_size": args.model})
    transcriber = Transcriber(config)
    pipeline = CleanupPipeline.rules() if args.clean else None

    if args.out:
        args.out.mkdir(parents=True, exist_ok=True)

    for path in args.files:
        if not path.exists():
            print(f"skip (not found): {path}", file=sys.stderr)
            continue
        audio = load_audio_16k_mono(path)
        result = transcriber.transcribe(audio, language=args.language)
        text = pipeline.run(result.text) if pipeline else result.text

        if args.out:
            dest = args.out / (path.stem + ".txt")
            dest.write_text(text, encoding="utf-8")
            print(f"wrote {dest}")
        else:
            print(f"# {path.name} [{result.language}, {result.duration:.1f}s]")
            print(text)
            print()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
