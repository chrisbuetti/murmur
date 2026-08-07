"""Tests for the rules cleanup pipeline."""

from __future__ import annotations

import pytest

from murmur_engine.cleanup import (
    CleanupPipeline,
    capitalize_first,
    collapse_doubles,
    normalize_whitespace,
    strip_fillers,
)


@pytest.mark.parametrize(
    ("raw", "expected"),
    [
        ("um hello there", " hello there"),
        ("this is uh a test", "this is  a test"),
        ("no fillers here", "no fillers here"),
        ("UM loud filler", " loud filler"),
    ],
)
def test_strip_fillers(raw: str, expected: str) -> None:
    assert strip_fillers(raw) == expected


@pytest.mark.parametrize(
    ("raw", "expected"),
    [
        ("the the cat", "the cat"),
        ("I I I think", "I think"),
        ("no repeats", "no repeats"),
    ],
)
def test_collapse_doubles(raw: str, expected: str) -> None:
    assert collapse_doubles(raw) == expected


def test_normalize_whitespace_trims_and_fixes_punctuation() -> None:
    assert normalize_whitespace("hello   world  .") == "hello world."


def test_capitalize_first() -> None:
    assert capitalize_first("hello") == "Hello"
    assert capitalize_first("") == ""


def test_full_pipeline_end_to_end() -> None:
    raw = "um so the the plan is uh   ready ."
    cleaned = CleanupPipeline.rules().run(raw)
    assert cleaned == "So the plan is ready."


def test_pipeline_is_composable() -> None:
    pipeline = CleanupPipeline(steps=[strip_fillers, normalize_whitespace])
    # capitalize_first is intentionally omitted, so no capitalization happens.
    assert pipeline.run("um hello") == "hello"
