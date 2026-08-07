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
from fastapi import FastAPI, Query, Request
from pydantic import BaseModel

from murmur_engine import __version__
from murmur_engine.cleanup import CleanupPipeline
from murmur_engine.config import EngineConfig
from murmur_engine.transcriber import Transcriber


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

    @app.post("/transcribe", response_model=TranscribeResponse)
    async def transcribe(
        request: Request,
        language: str = Query("auto"),
        sample_rate: int = Query(16000),
    ) -> TranscribeResponse:
        raw = await request.body()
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
