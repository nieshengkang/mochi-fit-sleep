"""Synchronous FastAPI routes for APP-13 morning journals."""

from __future__ import annotations

from fastapi import APIRouter, Header, Request
from fastapi.responses import JSONResponse

from app.auth_service import extract_bearer_token
from app.db import session_scope
from app.journal_service import JournalService
from app.schemas import (
    JournalDeleteRequest,
    JournalMoveRequest,
    JournalUpsertRequest,
)

router = APIRouter(prefix="/api/v1")


def _svc(request: Request) -> JournalService:
    return request.app.state.journal_service


@router.put("/journals/{wake_day}")
def upsert_journal(
    wake_day: str,
    payload: JournalUpsertRequest,
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        status, body = _svc(request).upsert_journal(
            db,
            token,
            request_id=payload.requestId,
            wake_day=wake_day,
            mood=payload.mood,
            bed_at_ms=payload.bedAtMs,
            wake_at_ms=payload.wakeAtMs,
            clear_times=payload.clearTimes,
            expected_version=payload.expectedVersion,
            consent_version=payload.consentVersion,
        )
        return JSONResponse(status_code=status, content=body)


@router.post("/journals/{journal_id}/move")
def move_journal(
    journal_id: str,
    payload: JournalMoveRequest,
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        status, body = _svc(request).move_journal(
            db,
            token,
            request_id=payload.requestId,
            journal_id=journal_id,
            from_wake_day=payload.fromWakeDay,
            to_wake_day=payload.toWakeDay,
            expected_version=payload.expectedVersion,
            mood=payload.mood,
            bed_at_ms=payload.bedAtMs,
            wake_at_ms=payload.wakeAtMs,
            clear_times=payload.clearTimes,
            consent_version=payload.consentVersion,
        )
        return JSONResponse(status_code=status, content=body)


@router.delete("/journals/{journal_id}")
def delete_journal(
    journal_id: str,
    payload: JournalDeleteRequest,
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        status, body = _svc(request).delete_journal(
            db,
            token,
            journal_id=journal_id,
            request_id=payload.requestId,
            expected_version=payload.expectedVersion,
        )
        return JSONResponse(status_code=status, content=body)
