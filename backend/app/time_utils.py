"""UTC millisecond clock and Asia/Shanghai (UTC+8, no DST) business-day helpers."""

from __future__ import annotations

import time
from datetime import datetime, timedelta, timezone

SHANGHAI_TZ = timezone(timedelta(hours=8), name="Asia/Shanghai")


def utc_now_ms() -> int:
    """Return current wall-clock time as non-negative UTC milliseconds."""
    return time.time_ns() // 1_000_000


def add_business_days_ms(start_ms: int, business_days: int) -> int:
    """Advance start_ms by N Asia/Shanghai business days (skipping Sat/Sun)."""
    if business_days <= 0:
        return start_ms
    current = datetime.fromtimestamp(start_ms / 1000.0, tz=timezone.utc).astimezone(
        SHANGHAI_TZ
    )
    added = 0
    while added < business_days:
        current += timedelta(days=1)
        if current.weekday() < 5:
            added += 1
    return int(round(current.timestamp() * 1000))
