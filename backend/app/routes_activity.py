"""Synchronous FastAPI routes for APP-11 workouts, sleep sessions, summaries, and wardrobe."""

from __future__ import annotations

from fastapi import APIRouter, Header, Query, Request
from fastapi.responses import JSONResponse

from app.activity_service import ActivityWardrobeService
from app.auth_service import extract_bearer_token
from app.db import session_scope
from app.schemas import (
    EquipOutfitRequest,
    HistoryCategory,
    RequestIdOnly,
    SleepSessionCreateRequest,
    WorkoutCreateRequest,
)

router = APIRouter(prefix="/api/v1")


def _svc(request: Request) -> ActivityWardrobeService:
    return request.app.state.activity_service


@router.post("/workouts")
def create_workout(
    payload: WorkoutCreateRequest,
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        status, body = _svc(request).create_workout(
            db,
            token,
            request_id=payload.requestId,
            workout_id=payload.workoutId,
            workout_type=payload.type,
            start_at_ms=payload.startAtMs,
            ended_at_ms=payload.endedAtMs,
            total_sec=payload.totalSec,
            seconds=payload.seconds,
            end_reason=payload.endReason,
            consent_version=payload.consentVersion,
            source_entry=payload.sourceEntry,
        )
        return JSONResponse(status_code=status, content=body)


@router.delete("/workouts/{workout_id}")
def delete_workout(
    workout_id: str,
    payload: RequestIdOnly,
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        status, body = _svc(request).delete_workout(
            db,
            token,
            workout_id=workout_id,
            request_id=payload.requestId,
        )
        return JSONResponse(status_code=status, content=body)


@router.post("/sessions")
def create_sleep_session(
    payload: SleepSessionCreateRequest,
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        status, body = _svc(request).create_sleep_session(
            db,
            token,
            request_id=payload.requestId,
            session_id=payload.sessionId,
            track_id=payload.trackId,
            start_at_ms=payload.startAtMs,
            ended_at_ms=payload.endedAtMs,
            total_sec=payload.totalSec,
            seconds=payload.seconds,
            interrupted=payload.interrupted,
            end_reason=payload.endReason,
            consent_version=payload.consentVersion,
        )
        return JSONResponse(status_code=status, content=body)


@router.delete("/sessions/{session_id}")
def delete_sleep_session(
    session_id: str,
    payload: RequestIdOnly,
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        status, body = _svc(request).delete_sleep_session(
            db,
            token,
            session_id=session_id,
            request_id=payload.requestId,
        )
        return JSONResponse(status_code=status, content=body)


@router.get("/home/summary")
def get_home_summary(
    request: Request,
    day: str = Query(...),
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        body = _svc(request).get_home_summary(db, token, day=day)
        return JSONResponse(status_code=200, content=body)


@router.get("/workouts/weekly")
def get_weekly_workouts(
    request: Request,
    weekStart: str = Query(...),
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        body = _svc(request).get_weekly_workouts(db, token, week_start=weekStart)
        return JSONResponse(status_code=200, content=body)


@router.get("/records/history")
def list_record_history(
    request: Request,
    category: HistoryCategory = Query(...),
    cursor: str | None = Query(default=None),
    limit: int = Query(default=20, ge=1, le=50),
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        body = _svc(request).list_record_history(
            db,
            token,
            category=category,
            cursor=cursor,
            limit=limit,
        )
        return JSONResponse(status_code=200, content=body)


@router.put("/me/wardrobe/equipped")
def equip_outfit(
    payload: EquipOutfitRequest,
    request: Request,
    authorization: str | None = Header(default=None),
) -> JSONResponse:
    token = extract_bearer_token(authorization)
    with session_scope(request.app.state.session_factory) as db:
        status, body = _svc(request).equip_outfit(
            db,
            token,
            request_id=payload.requestId,
            outfit_id=payload.outfitId,
        )
        return JSONResponse(status_code=status, content=body)
