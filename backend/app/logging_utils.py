"""Secret redaction utilities for logs and diagnostic output."""

from __future__ import annotations

import logging
import re
from typing import Iterable

_URL_SECRET_RE = re.compile(r"(mysql\+pymysql://[^:/@\s]+:)([^@\s]+)(@)")
_ARGON2_RE = re.compile(r"\$argon2(?:id|i|d)\$[^\s'\",}]+")
_KV_SECRET_RE = re.compile(
    r"(?i)(['\"]?\b("
    r"password|passwd|pwd|password_hash|newpassword|currentpassword|passwordhash|"
    r"secret|challenge_secret|challenge_secret_hash|challengesecret|"
    r"token|token_hash|session_token|sessiontoken|status_token|status_token_hash|statustoken|"
    r"reset_token|resettoken|verify_token|verifytoken|identity_token|identitytoken|"
    r"wechat_code|wechatcode|authorization"
    r")\b['\"]?\s*[:=]\s*['\"]?)([^'\"\s,;}\]]+)"
)
_BEARER_RE = re.compile(r"(?i)\b(Bearer\s+)([A-Za-z0-9._\-+/=]+)")


def redact_text(text: str, secrets: Iterable[str] = ()) -> str:
    """Mask known secrets and common credential patterns in text."""
    masked = text
    for secret in secrets:
        if secret:
            masked = masked.replace(secret, "***")
    masked = _URL_SECRET_RE.sub(r"\1***\3", masked)
    masked = _ARGON2_RE.sub("***", masked)
    masked = _BEARER_RE.sub(r"\1***", masked)
    masked = _KV_SECRET_RE.sub(r"\1***", masked)
    return masked


class SecretRedactionFilter(logging.Filter):
    """Logging filter that strips secrets from rendered log records."""

    def __init__(self, secrets: Iterable[str] = ()) -> None:
        super().__init__()
        self._secrets = tuple(s for s in secrets if s)

    def update_secrets(self, secrets: Iterable[str]) -> None:
        """Replace tracked secret strings."""
        self._secrets = tuple(s for s in secrets if s)

    def filter(self, record: logging.LogRecord) -> bool:
        message = record.getMessage()
        redacted = redact_text(message, self._secrets)
        record.msg = redacted
        record.args = ()
        if record.exc_info:
            record.exc_text = redact_text(
                logging.Formatter().formatException(record.exc_info), self._secrets
            )
            record.exc_info = None
        return True


def configure_logging(level: str = "INFO", secrets: Iterable[str] = ()) -> SecretRedactionFilter:
    """Attach a redaction filter to application, SQLAlchemy (incl. child Engine), and Uvicorn loggers."""
    secret_filter = SecretRedactionFilter(secrets)
    for logger_name in ("mochi", "sqlalchemy.engine", "sqlalchemy.engine.Engine", "uvicorn.error"):
        logger = logging.getLogger(logger_name)
        logger.setLevel(level.upper())
        logger.filters = [f for f in logger.filters if not isinstance(f, SecretRedactionFilter)]
        logger.addFilter(secret_filter)
    return secret_filter
