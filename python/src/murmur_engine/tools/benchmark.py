"""Model benchmark: compare whisper model sizes on speed and accuracy.

Given a folder of audio files and matching reference transcripts (same stem, .txt),
this measures per model:
    - real time factor (processing time / audio duration; lower is faster)
    - word error rate against the reference (lower is more accurate)

Prints a table so you can pick the right speed/accuracy tradeoff for your machine.

Usage:
    murmur-benchmark data/ --models tiny base small
"""

from __future__ import annotations

import argparse
import time
from dataclasses import dataclass
from pathlib import Path

from murmur_engine.config import EngineConfig
from murmur_engine.tools.batch import load_audio_16k_mono
from murmur_engine.transcriber import Transcriber


@dataclass(slots=True)
class ModelScore:
    model: str
    real_time_factor: float
    word_error_rate: float
    files: int


def word_error_rate(reference: str, hypothesis: str) -> float:
    """Compute WER using Levenshtein distance over word tokens.

    Standard formula: (substitutions + deletions + insertions) / reference words.
    """
    ref = reference.lower().split()
    hyp = hypothesis.lower().split()
    if not ref:
        return 0.0 if not hyp else 1.0

    # Classic dynamic programming edit distance on word lists.
    rows = len(ref) + 1
    cols = len(hyp) + 1
    dist = [[0] * cols for _ in range(rows)]
    for i in range(rows):
        dist[i][0] = i
    for j in range(cols):
        dist[0][j] = j
    for i in range(1, rows):
        for j in range(1, cols):
            cost = 0 if ref[i - 1] == hyp[j - 1] else 1
            dist[i][j] = min(
                dist[i - 1][j] + 1,  # deletion
                dist[i][j - 1] + 1,  # insertion
                dist[i - 1][j - 1] + cost,  # substitution
            )
    return dist[-1][-1] / len(ref)


def score_model(model: str, pairs: list[tuple[Path, str]]) -> ModelScore:
    """Run a single model across all audio/reference pairs."""
    config = EngineConfig(model_size=model)
    transcriber = Transcriber(config)

    total_audio = 0.0
    total_proc = 0.0
    total_wer = 0.0

    for audio_path, reference in pairs:
        audio = load_audio_16k_mono(audio_path)
        start = time.perf_counter()
        result = transcriber.transcribe(audio, language="auto")
        elapsed = time.perf_counter() - start

        total_audio += result.duration
        total_proc += elapsed
        total_wer += word_error_rate(reference, result.text)

    n = max(len(pairs), 1)
    return ModelScore(
        model=model,
        real_time_factor=total_proc / total_audio if total_audio else 0.0,
        word_error_rate=total_wer / n,
        files=len(pairs),
    )


def collect_pairs(data_dir: Path) -> list[tuple[Path, str]]:
    """Find audio files that have a sibling .txt reference transcript."""
    pairs: list[tuple[Path, str]] = []
    for audio in sorted(data_dir.iterdir()):
        if audio.suffix.lower() not in {".wav", ".mp3", ".m4a", ".flac"}:
            continue
        ref = audio.with_suffix(".txt")
        if ref.exists():
            pairs.append((audio, ref.read_text(encoding="utf-8").strip()))
    return pairs


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Benchmark whisper models on speed and WER.")
    parser.add_argument(
        "data",
        type=Path,
        help="Folder of audio files with matching .txt references.",
    )
    parser.add_argument(
        "--models",
        nargs="+",
        default=["tiny", "base", "small"],
        help="Model sizes to compare.",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    pairs = collect_pairs(args.data)
    if not pairs:
        print("No audio/reference pairs found. Put audio.wav next to audio.txt.")
        return 1

    print(f"Benchmarking {len(pairs)} clips across {len(args.models)} models\n")
    print(f"{'model':<12}{'RTF (lower=faster)':<22}{'WER (lower=better)':<20}{'files':<6}")
    print("-" * 60)
    for model in args.models:
        score = score_model(model, pairs)
        print(
            f"{score.model:<12}{score.real_time_factor:<22.3f}"
            f"{score.word_error_rate:<20.3f}{score.files:<6}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
