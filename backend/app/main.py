"""FastAPI application factory with probes, APP-09 auth, APP-11 activity, and APP-13 journals."""

from __future__ import annotations

import logging
from contextlib import asynccontextmanager
from typing import Any, Callable

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse

from app.activity_service import ActivityWardrobeService
from app.auth_service import AuthConsentService
from app.config import Settings
from app.db import check_db_connection, create_db_engine, create_session_factory
from app.errors import ApiError
from app.journal_service import JournalService
from app.logging_utils import configure_logging, redact_text
from app.ports import (
    AppleIdentityTokenVerifier,
    EmailSender,
    UnconfiguredAppleIdentityTokenVerifier,
    UnconfiguredEmailSender,
    UnconfiguredWechatCodeVerifier,
    WechatCodeVerifier,
)
from app.providers import AppleVerifier, SmtpSender, WechatMiniappVerifier
from app.routes_activity import router as activity_router
from app.routes_auth import router as auth_router
from app.routes_journals import router as journals_router
from app.security import PasswordService
from app.time_utils import utc_now_ms

logger = logging.getLogger("mochi.app")


def create_app(
    settings: Settings | None = None,
    *,
    email_sender: EmailSender | None = None,
    wechat_verifier: WechatCodeVerifier | None = None,
    apple_verifier: AppleIdentityTokenVerifier | None = None,
    now_fn: Callable[[], int] | None = None,
) -> FastAPI:
    """Build the FastAPI application with fail-closed external adapter ports."""
    resolved_settings = settings if settings is not None else Settings()
    configure_logging(
        level=resolved_settings.log_level,
        secrets=resolved_settings.secret_values(),
    )

    password_service = PasswordService(
        time_cost=resolved_settings.argon2_time_cost,
        memory_cost_kib=resolved_settings.argon2_memory_cost_kib,
        parallelism=resolved_settings.argon2_parallelism,
    )
    # Missing settings disable the entire channel, including challenge creation.
    cfg = resolved_settings
    if wechat_verifier is None and cfg.auth_wechat_enabled:
        if cfg.wechat_app_id.strip() and cfg.wechat_app_secret and cfg.wechat_app_secret.get_secret_value().strip():
            wechat_verifier = WechatMiniappVerifier(cfg.wechat_app_id.strip(), cfg.wechat_app_secret)
    if apple_verifier is None and cfg.auth_apple_enabled and cfg.apple_client_id.strip():
        apple_verifier = AppleVerifier(cfg.apple_client_id.strip())
    if email_sender is None and cfg.auth_password_enabled and cfg.email_delivery_enabled:
        if (cfg.smtp_host.strip() and cfg.smtp_username.strip() and cfg.smtp_sender.strip()
                and cfg.smtp_password and cfg.smtp_password.get_secret_value().strip()):
            email_sender = SmtpSender(cfg)
    resolved_settings = cfg.model_copy(update={
        "auth_wechat_enabled": cfg.auth_wechat_enabled and wechat_verifier is not None,
        "auth_apple_enabled": cfg.auth_apple_enabled and apple_verifier is not None,
        "email_delivery_enabled": cfg.email_delivery_enabled and email_sender is not None,
    })
    auth_service = AuthConsentService(
        resolved_settings,
        password_service,
        email_sender if email_sender is not None else UnconfiguredEmailSender(),
        wechat_verifier if wechat_verifier is not None else UnconfiguredWechatCodeVerifier(),
        apple_verifier if apple_verifier is not None else UnconfiguredAppleIdentityTokenVerifier(),
    )
    resolved_now_fn = now_fn if now_fn is not None else utc_now_ms
    activity_service = ActivityWardrobeService(
        resolved_settings, auth_service, now_fn=resolved_now_fn
    )
    journal_service = JournalService(resolved_settings, auth_service, now_fn=resolved_now_fn)

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        engine = create_db_engine(resolved_settings)
        app.state.settings = resolved_settings
        app.state.engine = engine
        app.state.session_factory = create_session_factory(engine)
        app.state.auth_service = auth_service
        app.state.activity_service = activity_service
        app.state.journal_service = journal_service
        logger.info(
            "Backend started env=%s dsn=%s",
            resolved_settings.env,
            resolved_settings.safe_dsn(),
        )
        try:
            yield
        finally:
            engine.dispose()
            logger.info("Backend stopped and database pool disposed")

    app = FastAPI(
        title="mochi-fit-sleep-backend",
        version="0.2.0",
        docs_url=None,
        redoc_url=None,
        openapi_url=None,
        lifespan=lifespan,
    )

    @app.exception_handler(ApiError)
    async def handle_api_error(_request: Request, exc: ApiError) -> JSONResponse:
        return exc.to_response()

    @app.exception_handler(RequestValidationError)
    async def handle_validation_error(
        _request: Request, exc: RequestValidationError
    ) -> JSONResponse:
        # Never echo raw client input (may include passwords or tokens) in validation details.
        safe_issues = [
            {"loc": list(item.get("loc", ())), "type": item.get("type", "invalid")}
            for item in exc.errors()
        ]
        return ApiError(
            400,
            "VALIDATION_ERROR",
            "Request payload validation failed.",
            details={"issues": safe_issues},
        ).to_response()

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

    app.include_router(auth_router)
    app.include_router(activity_router)
    app.include_router(journals_router)
    return app
