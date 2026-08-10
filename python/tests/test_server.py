"""API tests using a stubbed transcriber so no model download is needed.

These verify the HTTP contract the Swift client depends on: /health shape,
/transcribe accepting raw float32 bytes, and /cleanup behavior.
"""

from __future__ import annotations

import numpy as np
from fastapi.testclient import TestClient

from murmur_engine.config import EngineConfig
from murmur_engine.server import create_app
from murmur_engine.transcriber import TranscriptResult


class StubTranscriber:
    """Deterministic transcriber for tests: reports how many samples it saw."""

    def __init__(self, config: EngineConfig | None = None, is_ready: bool = True) -> None:
        self.config = config or EngineConfig()
        self._is_ready = is_ready

    def ready(self) -> bool:
        return self._is_ready

    def transcribe(self, samples: np.ndarray, language: str | None = None) -> TranscriptResult:
        return TranscriptResult(
            text=f"heard {len(samples)} samples",
            language=language or "auto",
            duration=len(samples) / 16_000.0,
        )


def make_client() -> TestClient:
    app = create_app(EngineConfig())
    app.state.transcriber = StubTranscriber()
    return TestClient(app)


def test_health() -> None:
    client = make_client()
    resp = client.get("/health")
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "ok"
    assert "version" in body


def test_transcribe_accepts_float32_bytes() -> None:
    client = make_client()
    samples = np.zeros(16_000, dtype=np.float32)  # 1 second of silence
    resp = client.post(
        "/transcribe?language=en&sample_rate=16000",
        content=samples.tobytes(),
        headers={"Content-Type": "application/octet-stream"},
    )
    assert resp.status_code == 200
    body = resp.json()
    assert body["text"] == "heard 16000 samples"
    assert body["language"] == "en"
    assert body["duration"] == 1.0


def test_cleanup_endpoint() -> None:
    client = make_client()
    resp = client.post("/cleanup", json={"text": "um the the plan is uh ready ."})
    assert resp.status_code == 200
    assert resp.json()["text"] == "The plan is ready."


def test_ready_when_model_loads() -> None:
    app = create_app(EngineConfig())
    app.state.transcriber = StubTranscriber(is_ready=True)
    client = TestClient(app)
    resp = client.get("/ready")
    assert resp.status_code == 200
    assert resp.json()["status"] == "ready"


def test_ready_returns_503_when_model_unavailable() -> None:
    app = create_app(EngineConfig())
    app.state.transcriber = StubTranscriber(is_ready=False)
    client = TestClient(app)
    resp = client.get("/ready")
    assert resp.status_code == 503


def test_transcribe_rejects_empty_body() -> None:
    client = make_client()
    resp = client.post(
        "/transcribe?language=en&sample_rate=16000",
        content=b"",
        headers={"Content-Type": "application/octet-stream"},
    )
    assert resp.status_code == 400


def test_transcribe_rejects_misaligned_body() -> None:
    client = make_client()
    resp = client.post(
        "/transcribe?language=en&sample_rate=16000",
        content=b"abc",  # 3 bytes, not a multiple of 4
        headers={"Content-Type": "application/octet-stream"},
    )
    assert resp.status_code == 400


def test_transcribe_rejects_bad_sample_rate() -> None:
    client = make_client()
    samples = np.zeros(16_000, dtype=np.float32)
    resp = client.post(
        "/transcribe?language=en&sample_rate=44100",
        content=samples.tobytes(),
        headers={"Content-Type": "application/octet-stream"},
    )
    assert resp.status_code == 400
