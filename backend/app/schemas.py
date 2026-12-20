"""Strict Pydantic request/response schemas aligned with docs/04-api/openapi.yaml."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator

REQUEST_ID_PATTERN = r"^[A-Za-z0-9._:-]{16,64}$"
HEX64_PATTERN = r"^[0-9a-fA-F]{64}$"
USERNAME_PATTERN = r"^[A-Za-z0-9_-]{3,32}$"


class StrictModel(BaseModel):
    """Reject unknown client fields (prevents spoofed accountId / userId injection)."""

    model_config = ConfigDict(extra="forbid")


class RequestIdOnly(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)


class ConsentUpdateRequest(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)
    saveEnabled: bool
    policyVersion: str = Field(min_length=1, max_length=32)
    expectedConsentVersion: int | None = Field(default=None, ge=1)


class DeletionRequestCreate(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)
    confirmText: str = Field(min_length=1, max_length=64)
    policyVersion: str = Field(min_length=1, max_length=32)


class PasswordRegisterRequest(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)
    username: str = Field(pattern=USERNAME_PATTERN)
    password: str = Field(min_length=8, max_length=128)
    acceptedPolicyVersion: str = Field(min_length=1, max_length=32)


class PasswordLoginRequest(StrictModel):
    username: str = Field(min_length=1, max_length=64)
    password: str = Field(min_length=1, max_length=128)


class PasswordChangeRequest(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)
    currentPassword: str = Field(min_length=1, max_length=128)
    newPassword: str = Field(min_length=8, max_length=128)


class PasswordResetRequest(StrictModel):
    email: str = Field(min_length=3, max_length=254)

    @field_validator("email")
    @classmethod
    def _strip_email(cls, v: str) -> str:
        return v.strip()


class PasswordResetConfirmRequest(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)
    resetToken: str = Field(min_length=16, max_length=256)
    newPassword: str = Field(min_length=8, max_length=128)


class EmailBindRequest(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)
    email: str = Field(min_length=3, max_length=254)

    @field_validator("email")
    @classmethod
    def _strip_email(cls, v: str) -> str:
        return v.strip()


class EmailVerifyRequest(StrictModel):
    verifyToken: str = Field(min_length=16, max_length=256)


class WechatChallengeCreateRequest(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)
    deviceBindingHash: str = Field(pattern=HEX64_PATTERN)


class WechatChallengeConfirmRequest(StrictModel):
    wechatCode: str = Field(min_length=1, max_length=256)


class WechatChallengeCancelRequest(StrictModel):
    challengeSecret: str = Field(min_length=16, max_length=256)
    deviceBindingHash: str = Field(pattern=HEX64_PATTERN)


class WechatExchangeRequest(StrictModel):
    challengeId: str = Field(min_length=1, max_length=64)
    challengeSecret: str = Field(min_length=16, max_length=256)
    deviceBindingHash: str = Field(pattern=HEX64_PATTERN)
    acceptedPolicyVersion: str = Field(min_length=1, max_length=32)


class AppleExchangeRequest(StrictModel):
    identityToken: str = Field(min_length=16, max_length=8192)
    nonce: str = Field(min_length=16, max_length=256)
    acceptedPolicyVersion: str = Field(min_length=1, max_length=32)


# Response type hints (serialized dicts also align 1:1 with OpenAPI schemas)
AccountStatus = Literal["active", "deleting", "deleted"]
