"""Privacy regression tests for diagnostics, formatted exceptions and access logs."""

import logging

import pytest
from uvicorn.logging import AccessFormatter

from app.logging_utils import SecretRedactionFilter, configure_logging, redact_text


@pytest.mark.parametrize(
    "text",
    [
        'POST /api/v1/auth/wechat/challenges/private-challenge/confirm?code=private-code',
        'https://api.weixin.qq.com/sns/jscode2session?appid=private-id&js_code=private-code',
        'smtps://private-user:private-pass@mail.example.test:465',
        'from private-sender@example.test for private-recipient@example.test',
        "MOCHI_SMTP_PASSWORD=private-key MOCHI_WECHAT_APP_SECRET=private-secret",
        "MOCHI_SMTP_HOST=private-host MOCHI_APPLE_CLIENT_ID=private-id",
        'password="truncated private value',
        """{"username":"private user","nonce":"private-nonce","openId":"private-openid"}""",
        "{'accountId':'private-account','deviceBindingHash':'private-binding','mood':'private-mood'}",
        "session_key=private-session Authorization: Basic private-B64==",
        'GET /api/v1/journals/private-id/move HTTP/1.1',
        'username="some \\"private\\" user" password="secret private text"',
    ],
)
def test_diagnostics_omit_personal_values(text):
    masked = redact_text(text)
    assert "private" not in masked
    assert "***" in masked


def test_access_formatter_keeps_operation_and_status():
    record = logging.LogRecord(
        "uvicorn.access", logging.INFO, __file__, 1, '%s - "%s %s HTTP/%s" %d',
        ("192.0.2.111:1234", "GET", "/api/v1/account/deletion-requests/private?q='private'", "1.1", 401),
        None,
    )
    assert SecretRedactionFilter().filter(record)
    formatter = AccessFormatter(
        fmt="%(client_addr)s %(request_line)s %(status_code)s", use_colors=False
    )
    for rendered in (formatter.format(record), record.getMessage()):
        assert "GET /api/v1/account/deletion-requests/***?*** HTTP/1.1" in rendered
        assert "401" in rendered
        assert "192.0.2.111" not in rendered and "private" not in rendered


def test_app_children_and_traceback_are_filtered(caplog):
    configure_logging(secrets=["fixture-key", "fixture-key-more"])
    configure_logging(secrets=["fixture-key", "fixture-key-more"])
    for name in ("mochi.app", "mochi.auth", "mochi.activity", "mochi.journal"):
        logger = logging.getLogger(name)
        assert sum(isinstance(f, SecretRedactionFilter) for f in logger.filters) == 1
        try:
            raise ValueError("openid=private_subject")
        except ValueError:
            logger.exception("Failure in %s: %s", name, "fixture-key-more")
        assert f"Failure in {name}: ***" in caplog.text
    assert "private_subject" not in caplog.text
    assert "fixture-key" not in caplog.text and "-more" not in caplog.text
