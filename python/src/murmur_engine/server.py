"""FastAPI application exposing the transcription and cleanup services.

Endpoints:
    GET  /health           liveness probe used by the Swift client
    POST /transcribe       raw float32 audio bytes in, transcript JSON out
    POST /cleanup          JSON text in, cleaned text out

The Swift client posts raw little endian float32 PCM at 16 kHz to /transcribe,
which avoids base64 bloat and keeps latency low.
"""

from __future__ import annotations

from typing import Any

import numpy as np
from fastapi import FastAPI, HTTPException, Query, Request
from pydantic import BaseModel

from murmur_engine import __version__
from murmur_engine.cleanup import CleanupPipeline
from murmur_engine.config import EngineConfig
from murmur_engine.transcriber import Transcriber

# 4 bytes per float32 sample. A body that is not a whole number of samples cannot
# be valid audio, so we reject it rather than let numpy raise a 500.
_FLOAT32_SIZE = 4
_SUPPORTED_SAMPLE_RATE = 16_000


class CleanupRequest(BaseModel):
    text: str


class CleanupResponse(BaseModel):
    text: str


class TranscribeResponse(BaseModel):
    text: str
    language: str
    duration: float


def create_app(config: EngineConfig | None = None) -> FastAPI:
    """Application factory so tests can inject a config or stub the transcriber."""
    cfg = config or EngineConfig.from_env()
    app = FastAPI(title="murmur-engine", version=__version__)
    app.state.transcriber = Transcriber(cfg)
    app.state.pipeline = CleanupPipeline.rules()

    @app.get("/health")
    def health() -> dict[str, Any]:
        return {"status": "ok", "version": __version__, "model": cfg.model_size}

    @app.get("/ready")
    def ready() -> dict[str, Any]:
        """Readiness probe: only reports ready if the model can actually load.

        The Swift client checks this before routing dictation here so a running
        but unusable sidecar (missing faster-whisper, bad model) does not swallow
        a transcription. Returns 503 when not ready so the client falls back.
        """
        transcriber: Transcriber = app.state.transcriber
        is_ready = transcriber.ready()
        if not is_ready:
            raise HTTPException(status_code=503, detail="model not ready")
        return {"status": "ready", "version": __version__, "model": cfg.model_size}

    # 4 bytes per float32 sample. A body that is not a whole number of samples
    # cannot be valid audio, so we reject it rather than let numpy raise a 500.
    @app.post("/transcribe", response_model=TranscribeResponse)
    async def transcribe(
        request: Request,
        language: str = Query("auto"),
        sample_rate: int = Query(16000),
    ) -> TranscribeResponse:
        if sample_rate != _SUPPORTED_SAMPLE_RATE:
            raise HTTPException(
                status_code=400,
                detail=f"unsupported sample_rate {sample_rate}; expected {_SUPPORTED_SAMPLE_RATE}",
            )
        raw = await request.body()
        if not raw:
            raise HTTPException(status_code=400, detail="empty request body")
        if len(raw) % _FLOAT32_SIZE != 0:
            raise HTTPException(
                status_code=400,
                detail="body length must be a multiple of 4 (float32 samples)",
            )
        samples = np.frombuffer(raw, dtype=np.float32)
        transcriber: Transcriber = app.state.transcriber
        result = transcriber.transcribe(samples, language=language)
        return TranscribeResponse(
            text=result.text,
            language=result.language,
            duration=result.duration,
        )

    @app.post("/cleanup", response_model=CleanupResponse)
    def cleanup(body: CleanupRequest) -> CleanupResponse:
        pipeline: CleanupPipeline = app.state.pipeline
        return CleanupResponse(text=pipeline.run(body.text))

    return app


app = create_app()
