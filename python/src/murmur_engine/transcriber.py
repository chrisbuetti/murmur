"""Speech to text via faster-whisper.

The Transcriber lazily loads the model on first use so importing the module (for
tests, tooling, or the CLI) is cheap. Audio comes in as a numpy float32 array at
16 kHz mono, matching what the Swift client records and sends.
"""

from __future__ import annotations

from dataclasses import dataclass
from functools import cached_property

import numpy as np

from murmur_engine.config import EngineConfig


@dataclass(frozen=True, slots=True)
class TranscriptResult:
    """A transcription result with a bit of useful metadata."""

    text: str
    language: str
    duration: float


class Transcriber:
    """Wraps a faster-whisper model behind a tiny, testable interface."""

    def __init__(self, config: EngineConfig | None = None) -> None:
        self.config = config or EngineConfig.from_env()

    def ready(self) -> bool:
        """Return True only if the model can actually be loaded.

        A liveness probe (the process is up) is not the same as being able to
        transcribe. Missing faster-whisper, a bad model, or a failed first load
        all leave the server running but useless. Touching the cached model here
        forces that work and surfaces the failure so the client can fall back to
        the native engine instead of getting a 500 mid dictation.
        """
        try:
            _ = self._model
            return True
        except Exception:  # any load failure means not ready
            return False

    @cached_property
    def _model(self) -> object:
        # Imported lazily so the package can be imported without the heavy dep
        # installed (useful for unit tests that stub transcription).
        from faster_whisper import WhisperModel

        return WhisperModel(
            self.config.model_size,
            device=self.config.device,
            compute_type=self.config.compute_type,
            download_root=self.config.download_root,
        )

    def transcribe(
        self,
        samples: np.ndarray,
        language: str | None = None,
    ) -> TranscriptResult:
        """Transcribe 16 kHz mono float32 audio.

        Args:
            samples: 1D float32 numpy array of PCM samples in [-1, 1].
            language: ISO code such as "en", or None/"auto" to auto detect.

        Returns:
            A TranscriptResult with the joined text and detected language.
        """
        audio = np.asarray(samples, dtype=np.float32).reshape(-1)
        lang = None if language in (None, "auto", "") else language

        segments, info = self._model.transcribe(  # type: ignore[attr-defined]
            audio,
            language=lang,
            beam_size=self.config.beam_size,
            vad_filter=True,
        )
        text = " ".join(seg.text.strip() for seg in segments).strip()
        return TranscriptResult(
            text=text,
            language=getattr(info, "language", lang or "unknown"),
            duration=float(len(audio)) / 16_000.0,
        )
