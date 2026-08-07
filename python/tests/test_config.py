"""Tests for EngineConfig, including environment variable parsing."""

from __future__ import annotations

import dataclasses

import pytest

from murmur_engine.config import EngineConfig


def test_defaults() -> None:
    cfg = EngineConfig()
    assert cfg.model_size == "small"
    assert cfg.port == 8756
    assert cfg.compute_type == "int8"


def test_from_env_reads_overrides(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("MURMUR_MODEL", "medium")
    monkeypatch.setenv("MURMUR_PORT", "9000")
    monkeypatch.setenv("MURMUR_BEAM_SIZE", "1")
    cfg = EngineConfig.from_env()
    assert cfg.model_size == "medium"
    assert cfg.port == 9000
    assert cfg.beam_size == 1


def test_config_is_frozen() -> None:
    cfg = EngineConfig()
    with pytest.raises(dataclasses.FrozenInstanceError):
        cfg.model_size = "tiny"  # type: ignore[misc]
