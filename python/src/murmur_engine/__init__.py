"""murmur_engine: optional Python transcription sidecar for the Murmur macOS app.

This package exposes a small FastAPI service that wraps faster-whisper for speech
to text, plus a pluggable text cleanup pipeline. The native Swift app talks to it
over HTTP only when the user opts into the Python engine, so Python is never a
hard requirement for end users. It also ships developer tools (batch transcription
and a model benchmark) for evaluating accuracy and speed.
"""

from murmur_engine.config import EngineConfig
from murmur_engine.transcriber import Transcriber

__all__ = ["EngineConfig", "Transcriber", "__version__"]
__version__ = "0.1.0"
