"""Strict Pydantic request/response schemas aligned with docs/04-api/openapi.yaml."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator

REQUEST_ID_PATTERN = r"^[A-Za-z0-9._:-]{16,64}$"
RECORD_ID_PATTERN = r"^[A-Za-z0-9._:-]{1,64}$"
HEX64_PATTERN = r"^[0-9a-fA-F]{64}$"
USERNAME_PATTERN = r"^[A-Za-z0-9_-]{3,32}$"
UINT64_MAX = 18_446_744_073_709_551_615
UINT32_MAX = 4_294_967_295


class StrictModel(BaseModel):
    """Reject unknown client fields (prevents spoofed accountId / userId injection)."""

    model_config = ConfigDict(extra="forbid")


class RequestIdOnly(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)


class ConsentUpdateRequest(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)
    saveEnabled: bool = Field(strict=True)
    policyVersion: str = Field(min_length=1, max_length=32)
    expectedConsentVersion: int | None = Field(default=None, ge=1, strict=True)

    @field_validator("expectedConsentVersion")
    @classmethod
    def validate_expected_consent_version(cls, value: int | None) -> int:
        # Only omission may skip the optimistic concurrency check. Reject explicit JSON null.
        if value is None:
            raise ValueError("expectedConsentVersion must be an integer when provided.")
        return value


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
WorkoutType = Literal["walk", "stretch", "run", "rope", "strength", "kettlebell"]
OutfitId = Literal[
    "moon_collar",
    "amber_headband",
    "moon_pillow",
    "cloud_cap",
    "aurora_phones",
    "star_trophy",
]
WorkoutEndReason = Literal["completed", "early_stop", "recovered_stop"]
WorkoutSourceEntry = Literal["normal", "a03_result_exception"]
SleepEndReason = Literal["timer_ended", "manual_stop", "interrupted"]
HistoryCategory = Literal["workouts", "sessions", "journals"]


class WorkoutCreateRequest(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)
    workoutId: str = Field(pattern=RECORD_ID_PATTERN)
    type: WorkoutType
    startAtMs: int = Field(ge=0, le=UINT64_MAX, strict=True)
    endedAtMs: int = Field(ge=0, le=UINT64_MAX, strict=True)
    totalSec: Literal[600, 900, 1200]
    seconds: int = Field(ge=0, le=UINT32_MAX, strict=True)
    endReason: WorkoutEndReason
    consentVersion: int = Field(ge=1, le=UINT32_MAX, strict=True)
    sourceEntry: WorkoutSourceEntry


class SleepSessionCreateRequest(StrictModel):
    """OpenAPI sleep session payload (intentionally excludes sourceEntry / A03 exception)."""

    requestId: str = Field(pattern=REQUEST_ID_PATTERN)
    sessionId: str = Field(pattern=RECORD_ID_PATTERN)
    trackId: str = Field(pattern=RECORD_ID_PATTERN)
    startAtMs: int = Field(ge=0, le=UINT64_MAX, strict=True)
    endedAtMs: int = Field(ge=0, le=UINT64_MAX, strict=True)
    totalSec: Literal[900, 1800, 3600]
    seconds: int = Field(ge=0, le=UINT32_MAX, strict=True)
    interrupted: bool = Field(strict=True)
    endReason: SleepEndReason
    consentVersion: int = Field(ge=1, le=UINT32_MAX, strict=True)


class EquipOutfitRequest(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)
    outfitId: OutfitId


JournalMood = Literal["good", "fine", "poor"]


class JournalUpsertRequest(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)
    mood: JournalMood
    bedAtMs: int | None = Field(default=None, ge=0, le=UINT64_MAX, strict=True)
    wakeAtMs: int | None = Field(default=None, ge=0, le=UINT64_MAX, strict=True)
    clearTimes: bool = Field(default=False, strict=True)
    expectedVersion: int = Field(ge=0, le=UINT32_MAX, strict=True)
    consentVersion: int = Field(ge=1, le=UINT32_MAX, strict=True)


class JournalMoveRequest(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)
    fromWakeDay: str = Field(min_length=10, max_length=10)
    toWakeDay: str = Field(min_length=10, max_length=10)
    expectedVersion: int = Field(ge=1, le=UINT32_MAX, strict=True)
    mood: JournalMood | None = Field(default=None)
    bedAtMs: int | None = Field(default=None, ge=0, le=UINT64_MAX, strict=True)
    wakeAtMs: int | None = Field(default=None, ge=0, le=UINT64_MAX, strict=True)
    clearTimes: bool = Field(default=False, strict=True)
    consentVersion: int = Field(ge=1, le=UINT32_MAX, strict=True)


class JournalDeleteRequest(StrictModel):
    requestId: str = Field(pattern=REQUEST_ID_PATTERN)
    expectedVersion: int = Field(ge=1, le=UINT32_MAX, strict=True)
