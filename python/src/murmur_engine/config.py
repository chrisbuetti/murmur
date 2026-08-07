"""Runtime configuration for the engine, sourced from environment variables.

Keeping config in one typed place makes the service easy to reason about and to
test. Every value has a sensible default so the engine runs with zero setup.
"""

from __future__ import annotations

import os
from dataclasses import dataclass


@dataclass(frozen=True, slots=True)
class EngineConfig:
    """Immutable engine configuration.

    Attributes:
        model_size: faster-whisper model name (tiny, base, small, medium, large-v3).
        device: "cpu", "cuda", or "auto".
        compute_type: precision for CTranslate2 (int8 is fast on CPU).
        host: bind address for the HTTP server.
        port: bind port. Must match the Swift EngineClient (default 8756).
        beam_size: whisper decoding beam width.
        download_root: where model weights are cached.
    """

    model_size: str = "small"
    device: str = "auto"
    compute_type: str = "int8"
    host: str = "127.0.0.1"
    port: int = 8756
    beam_size: int = 5
    download_root: str | None = None

    @classmethod
    def from_env(cls) -> EngineConfig:
        """Build a config from MURMUR_* environment variables."""
        return cls(
            model_size=os.getenv("MURMUR_MODEL", "small"),
            device=os.getenv("MURMUR_DEVICE", "auto"),
            compute_type=os.getenv("MURMUR_COMPUTE_TYPE", "int8"),
            host=os.getenv("MURMUR_HOST", "127.0.0.1"),
            port=int(os.getenv("MURMUR_PORT", "8756")),
            beam_size=int(os.getenv("MURMUR_BEAM_SIZE", "5")),
            download_root=os.getenv("MURMUR_DOWNLOAD_ROOT") or None,
        )
