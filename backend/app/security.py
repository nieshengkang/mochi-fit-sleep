"""Password hashing (Argon2id), opaque CSPRNG tokens, and canonical payload digests."""

from __future__ import annotations

import hashlib
import hmac
import json
import secrets
import uuid
from typing import Any

from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError, VerifyMismatchError


class PasswordService:
    """Salted slow-hash service backed by Argon2id."""

    def __init__(
        self,
        *,
        time_cost: int = 2,
        memory_cost_kib: int = 19456,
        parallelism: int = 1,
    ) -> None:
        self._hasher = PasswordHasher(
            time_cost=time_cost,
            memory_cost=memory_cost_kib,
            parallelism=parallelism,
        )
        self._dummy_hash = self._hasher.hash("mochi-anti-enum-placeholder-secret")

    def hash_password(self, raw_password: str) -> str:
        return self._hasher.hash(raw_password)

    def verify_password(self, password_hash: str, raw_password: str) -> bool:
        try:
            return bool(self._hasher.verify(password_hash, raw_password))
        except (VerifyMismatchError, VerificationError, InvalidHashError):
            return False

    def needs_rehash(self, password_hash: str) -> bool:
        return bool(self._hasher.check_needs_rehash(password_hash))

    def burn_verify_cost(self, raw_password: str) -> None:
        """Execute a dummy Argon2id verification to equalize unknown-username timing."""
        try:
            self._hasher.verify(self._dummy_hash, raw_password)
        except (VerifyMismatchError, VerificationError, InvalidHashError):
            pass


def new_public_id(prefix: str) -> str:
    """Generate a compact ASCII case-sensitive identifier."""
    return f"{prefix}_{uuid.uuid4().hex}"


def generate_opaque_token(num_bytes: int = 32) -> str:
    """Generate a URL-safe CSPRNG opaque token."""
    return secrets.token_urlsafe(num_bytes)


def sha256_hex(value: str) -> str:
    """Return lowercase 64-char SHA-256 hex digest of UTF-8 text."""
    return hashlib.sha256(value.encode("utf-8")).hexdigest()


def constant_time_equal(left: str, right: str) -> bool:
    """Constant-time string comparison for digests and secrets."""
    return hmac.compare_digest(left.encode("utf-8"), right.encode("utf-8"))


def canonical_payload_sha256(payload: dict[str, Any]) -> str:
    """Deterministic SHA-256 digest of a JSON-serializable request payload."""
    encoded = json.dumps(payload, sort_keys=True, separators=(",", ":"), ensure_ascii=False)
    return sha256_hex(encoded)
