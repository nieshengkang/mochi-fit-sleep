"""Synchronous SQLAlchemy 2 engine and session helpers for isolated MySQL."""

from __future__ import annotations

from contextlib import contextmanager
from typing import Iterator

from sqlalchemy import create_engine, text
from sqlalchemy.engine import Engine
from sqlalchemy.orm import Session, sessionmaker

from app.config import Settings


def create_db_engine(settings: Settings) -> Engine:
    """Create a synchronous SQLAlchemy engine with bounded pool budget."""
    return create_engine(
        settings.build_sqlalchemy_url(),
        pool_pre_ping=True,
        hide_parameters=True,
        pool_size=settings.db_pool_size,
        max_overflow=settings.db_max_overflow,
        pool_timeout=settings.db_pool_timeout,
        pool_recycle=settings.db_pool_recycle,
        connect_args={"connect_timeout": settings.db_connect_timeout},
        future=True,
    )


def create_session_factory(engine: Engine) -> sessionmaker[Session]:
    """Create a synchronous session factory."""
    return sessionmaker(bind=engine, autoflush=False, autocommit=False, expire_on_commit=False)


@contextmanager
def session_scope(session_factory: sessionmaker[Session]) -> Iterator[Session]:
    """Provide a request-scoped synchronous session that always closes cleanly."""
    session = session_factory()
    try:
        yield session
    finally:
        session.close()


def check_db_connection(session_factory: sessionmaker[Session]) -> str:
    """Verify database connectivity via SELECT 1 and return MySQL version."""
    with session_scope(session_factory) as session:
        ok = session.execute(text("SELECT 1")).scalar_one()
        if ok != 1:
            raise RuntimeError("Unexpected SELECT 1 result")
        version = session.execute(text("SELECT VERSION()")).scalar_one()
        return str(version)
