"""Secret redaction utilities for logs and diagnostic output."""

from __future__ import annotations

import logging
import re
from typing import Iterable

_URL_SECRET_RE = re.compile(r"(?i)(\b(?:mysql\+pymysql|https?|smtps?)://)[^/@\s]+@")
_QUERY_RE = re.compile(r"""\?[^\s'"<>]+""")
_RECORD_PATH_RE = re.compile(
    r"""(/(?:account/deletion-requests|auth/wechat/challenges|sessions|journals|workouts)/)"""
    r"""(?!weekly(?:[/?\s]|$))[^/?\s'"<>]+"""
)
_EMAIL_RE = re.compile(r"(?i)\b[a-z0-9._%+-]{1,254}@[a-z0-9.-]+\.[a-z]{2,}\b")
_ARGON2_RE = re.compile(r"\$argon2(?:id|i|d)\$[^\s'\",}]+")
_KV_SECRET_RE = re.compile(
    r"(?i)(['\"]?\b("
    r"password|passwd|pwd|password_hash|newpassword|currentpassword|passwordhash|"
    r"secret|challenge_secret|challenge_secret_hash|challengesecret|"
    r"token|token_hash|session_token|sessiontoken|status_token|status_token_hash|statustoken|"
    r"reset_token|resettoken|verify_token|verifytoken|identity_token|identitytoken|"
    r"wechat_code|wechatcode|authorization|js_code|session_key|nonce|access_token|refresh_token|"
    r"(?:mochi_)?(?:smtp_(?:host|username|password|sender)|wechat_app_(?:id|secret)|"
    r"apple_(?:audience|client_id))|"
    r"email(?:_norm)?|target_email_norm|username(?:_norm|_display)?|provider_subject|"
    r"(?:confirmed_)?(?:open|union)_?id|(?:account|challenge|deletion_?request|session)_?id|"
    r"device_?binding_?hash|mood|wake_?day|(?:bed|wake)_?at_?ms"
    r")\b['\"]?\s*[:=]\s*)"
    r"""(?:"(?:\\.|[^"\\])*(?:"|$)|'(?:\\.|[^'\\])*(?:'|$)|[^'"\s,;}\]]+)"""
)
_BEARER_RE = re.compile(r"(?i)\b((?:Bearer|Basic)\s+)([A-Za-z0-9._\-+/=]+)")


def redact_text(text: str, secrets: Iterable[str] = ()) -> str:
    """Mask known secrets and common credential patterns in text."""
    masked = text
    for secret in sorted(secrets, key=len, reverse=True):
        if secret:
            masked = masked.replace(secret, "***")
    masked = _URL_SECRET_RE.sub(r"\1***@", masked)
    masked = _QUERY_RE.sub("?***", masked)
    masked = _RECORD_PATH_RE.sub(r"\1***", masked)
    masked = _EMAIL_RE.sub("***", masked)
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
        if record.name == "uvicorn.access" and isinstance(record.args, tuple) and len(record.args) == 5:
            # AccessFormatter unpacks exactly five arguments, including a numeric status.
            _, method, path, version, status = record.args
            path, query, _ = str(path).partition("?")
            safe_path = redact_text(path, self._secrets) + ("?***" if query else "")
            record.args = ("***", method, safe_path, version, status)
        else:
            record.msg = redact_text(record.getMessage(), self._secrets)
            record.args = ()
        if record.exc_info:
            record.exc_text = redact_text(
                logging.Formatter().formatException(record.exc_info), self._secrets
            )
            record.exc_info = None
        elif record.exc_text:
            record.exc_text = redact_text(record.exc_text, self._secrets)
        if record.stack_info:
            record.stack_info = redact_text(record.stack_info, self._secrets)
        return True


def configure_logging(level: str = "INFO", secrets: Iterable[str] = ()) -> SecretRedactionFilter:
    """Attach a redaction filter to application, SQLAlchemy (incl. child Engine), and Uvicorn loggers."""
    secret_filter = SecretRedactionFilter(secrets)
    # Parent logger filters do not run for records propagated from a child.
    names = {
        "mochi", "mochi.app", "mochi.auth", "mochi.activity", "mochi.journal",
        "sqlalchemy.engine", "sqlalchemy.engine.Engine", "uvicorn.error", "uvicorn.access",
    }
    for logger_name in names:
        logger = logging.getLogger(logger_name)
        logger.setLevel(level.upper())
        logger.filters = [f for f in logger.filters if not isinstance(f, SecretRedactionFilter)]
        logger.addFilter(secret_filter)
    return secret_filter
