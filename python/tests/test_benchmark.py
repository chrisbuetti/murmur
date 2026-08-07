"""Tests for the word error rate metric used by the benchmark tool."""

from __future__ import annotations

from murmur_engine.tools.benchmark import word_error_rate


def test_identical_strings_have_zero_wer() -> None:
    assert word_error_rate("the quick brown fox", "the quick brown fox") == 0.0


def test_single_substitution() -> None:
    # one wrong word out of four
    assert word_error_rate("the quick brown fox", "the quick brown dog") == 0.25


def test_deletion_and_insertion() -> None:
    assert word_error_rate("hello world", "hello") == 0.5
    assert word_error_rate("hello", "hello world") == 1.0


def test_empty_reference() -> None:
    assert word_error_rate("", "") == 0.0
    assert word_error_rate("", "unexpected") == 1.0


def test_case_insensitive() -> None:
    assert word_error_rate("Hello World", "hello world") == 0.0
