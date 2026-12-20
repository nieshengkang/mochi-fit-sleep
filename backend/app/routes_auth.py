"""Synchronous FastAPI routes for APP-09 auth, session, consent, and deletion."""

from __future__ import annotations

from fastapi import APIRouter, Header, Request
from fastapi.responses import JSONResponse

from app.auth_service import AuthConsentService, extract_bearer_token
from app.db import session_scope
from app.schemas import (
    AppleExchangeRequest,
    ConsentUpdateRequest,
    DeletionRequestCreate,
    EmailBindRequest,
    EmailVerifyRequest,
    PasswordChangeRequest,
    PasswordLoginRequest,
    PasswordRegisterRequest,
    PasswordResetConfirmRequest,
    PasswordResetRequest,
    RequestIdOnly,
    WechatChallengeCancelRequest,
    WechatChallengeConfirmRequest,
    WechatChallengeCreateRequest,
    WechatExchangeRequest,
)

router = APIRouter(prefix="/api/v1")


def _svc(request: Request) -> AuthConsentService:
    return request.app.state.auth_service


@router.get("/me")
def get_me(
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        return JSONResponse(status_code=200, content=_svc(request).get_me(db, token))


@router.post("/auth/logout")
def logout(
    payload: RequestIdOnly,
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        status, body = _svc(request).logout(db, token, payload.requestId)
        return JSONResponse(status_code=status, content=body)


@router.put("/me/consent")
def update_consent(
    payload: ConsentUpdateRequest,
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        status, body = _svc(request).update_consent(
            db,
            token,
            request_id=payload.requestId,
            save_enabled=payload.saveEnabled,
            policy_version=payload.policyVersion,
            expected_consent_version=payload.expectedConsentVersion,
        )
        return JSONResponse(status_code=status, content=body)


@router.post("/account/deletion-requests")
def create_deletion_request(
    payload: DeletionRequestCreate,
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        status, body = _svc(request).create_deletion_request(
            db,
            token,
            request_id=payload.requestId,
            confirm_text=payload.confirmText,
            policy_version=payload.policyVersion,
        )
        return JSONResponse(status_code=status, content=body)


@router.get("/account/deletion-requests/{deletion_request_id}")
def get_deletion_request_status(
    deletion_request_id: str,
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    status_token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        body = _svc(request).get_deletion_request_status(db, deletion_request_id, status_token)
        return JSONResponse(status_code=200, content=body)


@router.post("/auth/password/register")
def register_password_account(
    payload: PasswordRegisterRequest,
    request: Request,
) -> JSONResponse:
    with session_scope(request.app.state.session_factory) as db:
        body = _svc(request).register_password(
            db,
            request_id=payload.requestId,
            username=payload.username,
            password=payload.password,
            accepted_policy_version=payload.acceptedPolicyVersion,
        )
        return JSONResponse(status_code=201, content=body)


@router.post("/auth/password/login")
def login_with_password(
    payload: PasswordLoginRequest,
    request: Request,
) -> JSONResponse:
    with session_scope(request.app.state.session_factory) as db:
        body = _svc(request).login_password(
            db,
            username=payload.username,
            password=payload.password,
        )
        return JSONResponse(status_code=200, content=body)


@router.post("/auth/password/change")
def change_password(
    payload: PasswordChangeRequest,
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        status, body = _svc(request).change_password(
            db,
            token,
            request_id=payload.requestId,
            current_password=payload.currentPassword,
            new_password=payload.newPassword,
        )
        return JSONResponse(status_code=status, content=body)


@router.post("/auth/password/reset/request")
def request_password_reset(
    payload: PasswordResetRequest,
    request: Request,
) -> JSONResponse:
    with session_scope(request.app.state.session_factory) as db:
        body = _svc(request).request_password_reset(db, email=payload.email)
        return JSONResponse(status_code=202, content=body)


@router.post("/auth/password/reset/confirm")
def confirm_password_reset(
    payload: PasswordResetConfirmRequest,
    request: Request,
) -> JSONResponse:
    with session_scope(request.app.state.session_factory) as db:
        body = _svc(request).confirm_password_reset(
            db,
            request_id=payload.requestId,
            reset_token=payload.resetToken,
            new_password=payload.newPassword,
        )
        return JSONResponse(status_code=200, content=body)


@router.post("/me/email/bind-request")
def request_email_bind(
    payload: EmailBindRequest,
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        status, body = _svc(request).request_email_bind(
            db,
            token,
            request_id=payload.requestId,
            email=payload.email,
        )
        return JSONResponse(status_code=status, content=body)


@router.post("/me/email/verify")
def verify_bound_email(
    payload: EmailVerifyRequest,
    request: Request,
) -> JSONResponse:
    with session_scope(request.app.state.session_factory) as db:
        body = _svc(request).verify_email_token(db, verify_token=payload.verifyToken)
        return JSONResponse(status_code=200, content=body)


@router.post("/auth/wechat/challenges")
def create_wechat_login_challenge(
    payload: WechatChallengeCreateRequest,
    request: Request,
) -> JSONResponse:
    with session_scope(request.app.state.session_factory) as db:
        body = _svc(request).create_wechat_challenge(
            db,
            request_id=payload.requestId,
            device_binding_hash=payload.deviceBindingHash,
        )
        return JSONResponse(status_code=201, content=body)


@router.post("/auth/wechat/challenges/{challenge_id}/confirm")
def confirm_wechat_login_challenge(
    challenge_id: str,
    payload: WechatChallengeConfirmRequest,
    request: Request,
) -> JSONResponse:
    with session_scope(request.app.state.session_factory) as db:
        body = _svc(request).confirm_wechat_challenge(
            db,
            challenge_id=challenge_id,
            wechat_code=payload.wechatCode,
        )
        return JSONResponse(status_code=200, content=body)


@router.post("/auth/wechat/challenges/{challenge_id}/cancel")
def cancel_wechat_login_challenge(
    challenge_id: str,
    payload: WechatChallengeCancelRequest,
    request: Request,
) -> JSONResponse:
    with session_scope(request.app.state.session_factory) as db:
        body = _svc(request).cancel_wechat_challenge(
            db,
            challenge_id=challenge_id,
            challenge_secret=payload.challengeSecret,
            device_binding_hash=payload.deviceBindingHash,
        )
        return JSONResponse(status_code=200, content=body)


@router.post("/auth/wechat/exchange")
def exchange_wechat_login_challenge(
    payload: WechatExchangeRequest,
    request: Request,
) -> JSONResponse:
    with session_scope(request.app.state.session_factory) as db:
        body = _svc(request).exchange_wechat_challenge(
            db,
            challenge_id=payload.challengeId,
            challenge_secret=payload.challengeSecret,
            device_binding_hash=payload.deviceBindingHash,
            accepted_policy_version=payload.acceptedPolicyVersion,
        )
        return JSONResponse(status_code=200, content=body)


@router.post("/auth/apple/exchange")
def exchange_apple_identity(
    payload: AppleExchangeRequest,
    request: Request,
) -> JSONResponse:
    with session_scope(request.app.state.session_factory) as db:
        body = _svc(request).exchange_apple_identity(
            db,
            identity_token=payload.identityToken,
            nonce=payload.nonce,
            accepted_policy_version=payload.acceptedPolicyVersion,
        )
        return JSONResponse(status_code=200, content=body)
