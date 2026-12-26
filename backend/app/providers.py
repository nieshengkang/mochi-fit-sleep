"""Opt-in external adapters. No provider I/O at import time or during startup."""

from __future__ import annotations

import http.client
import json
import re
import smtplib
import ssl
import threading
import time
from datetime import datetime
from email.message import EmailMessage
from email.headerregistry import Address
from urllib.parse import urlencode

import jwt
from pydantic import SecretStr

from app.config import Settings
from app.ports import ProviderUnavailable, VerifiedAppleIdentity, VerifiedWechatIdentity
from app.security import constant_time_equal, sha256_hex
from app.time_utils import SHANGHAI_TZ

_MAX_JSON = 65536
_TIMEOUT = 5


def _get_json(host: str, path: str) -> dict:
    # The miniapp secret is in the query. Do not follow redirects or log URLs.
    connection = http.client.HTTPSConnection(host, timeout=_TIMEOUT, context=ssl.create_default_context())
    try:
        connection.request("GET", path, headers={"Accept": "application/json"})
        response = connection.getresponse()
        if response.status != 200:
            raise ProviderUnavailable()
        body = response.read(_MAX_JSON + 1)
        if len(body) > _MAX_JSON:
            raise ProviderUnavailable()
        obj = json.loads(body)
        if not isinstance(obj, dict):
            raise ProviderUnavailable()
        return obj
    except (OSError, http.client.HTTPException, ValueError, RecursionError):
        raise ProviderUnavailable() from None
    finally:
        connection.close()


def _subject(value: object) -> str:
    # Storage uses ASCII binary columns with a 128-character limit.
    if not isinstance(value, str) or not re.fullmatch(r"[!-~]{1,128}", value):
        raise ValueError("Invalid provider identity")
    return value


class WechatMiniappVerifier:
    def __init__(self, app_id: str, secret: SecretStr):
        self._app_id = app_id
        self._secret = secret

    def verify_code(self, wechat_code: str) -> VerifiedWechatIdentity:
        query = urlencode({
            "appid": self._app_id,
            "secret": self._secret.get_secret_value(),
            "js_code": wechat_code,
            "grant_type": "authorization_code",
        })
        data = _get_json("api.weixin.qq.com", "/sns/jscode2session?" + query)
        error = data.get("errcode", 0)
        if error in (-1, 45011):
            raise ProviderUnavailable()
        if type(error) is not int or error != 0:
            raise ValueError("WeChat code rejected")
        # Never expose session_key or use unionid to merge identities.
        return VerifiedWechatIdentity(
            _subject(data.get("openid")),
            _subject(data["unionid"]) if "unionid" in data else None,
        )


class AppleVerifier:
    def __init__(self, audience: str):
        self._audience = audience
        self._keys: dict[str, jwt.PyJWK] = {}
        self._loaded_at = float("-inf")
        self._next_attempt = float("-inf")
        self._lock = threading.Lock()

    def _key(self, kid: str) -> jwt.PyJWK:
        # Refresh on rotation, but don't let arbitrary kid values fan out to Apple.
        with self._lock:
            now = time.monotonic()
            if now - self._loaded_at < 300 and kid in self._keys:
                return self._keys[kid]
            if now >= self._next_attempt:
                self._next_attempt = now + 30
                data = _get_json("appleid.apple.com", "/auth/keys")
                keys = {}
                try:
                    for key in data["keys"]:
                        if (key["kty"], key.get("alg"), key.get("use")) != ("RSA", "RS256", "sig"):
                            continue
                        key_id = _subject(key["kid"])
                        if key_id in keys:
                            raise ProviderUnavailable()
                        keys[key_id] = jwt.PyJWK.from_dict(key, algorithm="RS256")
                except (KeyError, TypeError, ValueError, jwt.PyJWTError):
                    raise ProviderUnavailable() from None
                if not keys:
                    raise ProviderUnavailable()
                self._keys = keys
                self._loaded_at = now
            if now - self._loaded_at >= 300:
                raise ProviderUnavailable()
            if kid not in self._keys:
                raise ValueError("Unknown Apple signing key")
            return self._keys[kid]

    def verify_identity_token(self, identity_token: str, nonce: str) -> VerifiedAppleIdentity:
        header = jwt.get_unverified_header(identity_token)
        if header.get("alg") != "RS256" or not nonce:
            raise ValueError("Invalid Apple token")
        key = self._key(_subject(header.get("kid")))
        claims = jwt.decode(
            identity_token, key, algorithms=["RS256"],
            issuer="https://appleid.apple.com", audience=self._audience,
            options={
                "require": ["iss", "aud", "sub", "exp", "iat", "nonce"],
                "strict_aud": True,
            },
        )
        # AppDelegate sends the lowercase SHA-256 hex digest to Apple.
        actual = claims["nonce"]
        if not isinstance(actual, str) or not constant_time_equal(actual, sha256_hex(nonce)):
            raise ValueError("Invalid Apple nonce")
        return VerifiedAppleIdentity(sub=_subject(claims["sub"]))


class SmtpSender:
    """Implicit TLS only, authenticated after certificate and host verification."""

    def __init__(self, settings: Settings):
        self._settings = settings
        self._sender = Address(addr_spec=settings.smtp_sender)

    def _deliver(self, recipient: str, action: str, token: str, expires_at_ms: int) -> None:
        cfg = self._settings
        msg = EmailMessage()
        msg["Subject"] = f"煤球运动睡眠助手 · {action}"
        msg["From"] = self._sender
        msg["To"] = Address(addr_spec=recipient)
        expires = datetime.fromtimestamp(expires_at_ms / 1000, SHANGHAI_TZ)
        msg.set_content(
            f"请在应用内完成{action}。一次性令牌如下：\n\n{token}\n\n"
            f"有效期至北京时间 {expires:%Y-%m-%d %H:%M:%S}。请勿转发。非本人操作请忽略此邮件。"
        )
        try:
            client = smtplib.SMTP_SSL(
                cfg.smtp_host, cfg.smtp_port, timeout=_TIMEOUT, context=ssl.create_default_context()
            )
            try:
                client.login(cfg.smtp_username, cfg.smtp_password.get_secret_value())
                if client.send_message(msg, from_addr=self._sender.addr_spec, to_addrs=[recipient]):
                    raise ProviderUnavailable()
            finally:
                # DATA acknowledgement determines delivery. Avoid retrying on a failed QUIT.
                client.close()
        except (OSError, ValueError):
            raise ProviderUnavailable() from None

    def send_email_verification(self, to_email: str, token: str, expires_at_ms: int) -> None:
        self._deliver(to_email, "验证邮箱", token, expires_at_ms)

    def send_password_reset(self, to_email: str, token: str, expires_at_ms: int) -> None:
        self._deliver(to_email, "重置密码", token, expires_at_ms)
