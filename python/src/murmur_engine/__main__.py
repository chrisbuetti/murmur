"""Console entry point: `python -m murmur_engine` or `murmur-engine`.

Starts the uvicorn server bound to the configured host and port. The Swift app
expects it at 127.0.0.1:8756 by default.
"""

from __future__ import annotations

import uvicorn

from murmur_engine.config import EngineConfig


def main() -> None:
    """Launch the HTTP engine using environment driven config."""
    cfg = EngineConfig.from_env()
    print(f"Starting murmur-engine on http://{cfg.host}:{cfg.port} (model={cfg.model_size})")
    uvicorn.run(
        "murmur_engine.server:app",
        host=cfg.host,
        port=cfg.port,
        log_level="info",
    )


if __name__ == "__main__":
    main()
