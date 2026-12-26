"""External integration ports with fail-closed default adapters."""

from __future__ import annotations

from dataclasses import dataclass
from typing import Protocol


class ProviderUnavailable(Exception):
    """A sanitized transient transport or provider error."""


@dataclass(frozen=True)
class VerifiedWechatIdentity:
    open_id: str
    union_id: str | None = None


@dataclass(frozen=True)
class VerifiedAppleIdentity:
    sub: str
    email: str | None = None
    email_verified: bool = False


class EmailSender(Protocol):
    """Port for sending verification and password reset emails."""

    def send_email_verification(self, to_email: str, token: str, expires_at_ms: int) -> None: ...

    def send_password_reset(self, to_email: str, token: str, expires_at_ms: int) -> None: ...


class WechatCodeVerifier(Protocol):
    """Port for exchanging a miniapp login code with WeChat servers."""

    def verify_code(self, wechat_code: str) -> VerifiedWechatIdentity: ...


class AppleIdentityTokenVerifier(Protocol):
    """Port for verifying an Apple Identity Token JWT (sig, iss, aud, exp, nonce)."""

    def verify_identity_token(self, identity_token: str, nonce: str) -> VerifiedAppleIdentity: ...


class UnconfiguredEmailSender:
    """Fail-closed email sender used until real SMTP credentials are approved."""

    def send_email_verification(self, to_email: str, token: str, expires_at_ms: int) -> None:
        raise RuntimeError("Email delivery adapter is not configured")

    def send_password_reset(self, to_email: str, token: str, expires_at_ms: int) -> None:
        raise RuntimeError("Email delivery adapter is not configured")


class UnconfiguredWechatCodeVerifier:
    """Fail-closed WeChat verifier used until platform credentials are approved."""

    def verify_code(self, wechat_code: str) -> VerifiedWechatIdentity:
        raise RuntimeError("WeChat verifier adapter is not configured")


class UnconfiguredAppleIdentityTokenVerifier:
    """Fail-closed Apple verifier used until platform credentials are approved."""

    def verify_identity_token(self, identity_token: str, nonce: str) -> VerifiedAppleIdentity:
        raise RuntimeError("Apple verifier adapter is not configured")
