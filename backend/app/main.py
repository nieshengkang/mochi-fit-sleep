"""FastAPI application factory with liveness and readiness probes only."""

from __future__ import annotations

import logging
from contextlib import asynccontextmanager
from typing import Any

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse

from app.config import Settings
from app.db import check_db_connection, create_db_engine, create_session_factory
from app.logging_utils import configure_logging, redact_text

logger = logging.getLogger("mochi.app")


def create_app(settings: Settings | None = None) -> FastAPI:
    """Build the minimal FastAPI application without any business routes."""
    resolved_settings = settings if settings is not None else Settings()
    configure_logging(
        level=resolved_settings.log_level,
        secrets=resolved_settings.secret_values(),
    )

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        engine = create_db_engine(resolved_settings)
        app.state.settings = resolved_settings
        app.state.engine = engine
        app.state.session_factory = create_session_factory(engine)
        logger.info(
            "Backend scaffold started env=%s dsn=%s",
            resolved_settings.env,
            resolved_settings.safe_dsn(),
        )
        try:
            yield
        finally:
            engine.dispose()
            logger.info("Backend scaffold stopped and database pool disposed")

    app = FastAPI(
        title="mochi-fit-sleep-backend",
        version="0.1.0",
        docs_url=None,
        redoc_url=None,
        openapi_url=None,
        lifespan=lifespan,
    )

    @app.get("/healthz")
    def healthz(request: Request) -> dict[str, Any]:
        """Process liveness endpoint."""
        cfg: Settings = request.app.state.settings
        return {"status": "ok", "env": cfg.env}

    @app.get("/readyz")
    def readyz(request: Request) -> JSONResponse:
        """Database readiness endpoint using synchronous SQLAlchemy session."""
        cfg: Settings = request.app.state.settings
        try:
            version = check_db_connection(request.app.state.session_factory)
            return JSONResponse(
                status_code=200,
                content={"status": "ready", "database": "ok", "mysql_version": version},
            )
        except Exception as exc:
            safe_error = redact_text(str(exc), cfg.secret_values())
            logger.warning("Readiness check failed: %s", safe_error)
            return JSONResponse(
                status_code=503,
                content={"status": "not_ready", "database": "unavailable"},
            )

    return app
