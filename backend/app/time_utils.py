"""UTC millisecond clock and Asia/Shanghai (UTC+8, no DST) calendar helpers."""

from __future__ import annotations

import re
import time
from collections.abc import Iterable
from datetime import date, datetime, timedelta, timezone

SHANGHAI_TZ = timezone(timedelta(hours=8), name="Asia/Shanghai")
SHANGHAI_OFFSET_MS = 8 * 3600 * 1000
MS_PER_DAY = 86_400_000
_EPOCH_DATE = date(1970, 1, 1)
_DAY_RE = re.compile(r"^(\d{4})-(\d{2})-(\d{2})$", re.ASCII)


def utc_now_ms() -> int:
    """Return current wall-clock time as non-negative UTC milliseconds."""
    return time.time_ns() // 1_000_000


def parse_beijing_day(raw: str) -> date:
    """Parse a strict YYYY-MM-DD calendar date string."""
    match = _DAY_RE.fullmatch(raw)
    if match is None:
        raise ValueError(f"Invalid Beijing day format: {raw!r}")
    year, month, day = (int(match.group(1)), int(match.group(2)), int(match.group(3)))
    return date(year, month, day)


def beijing_day_from_ms(ts_ms: int) -> str:
    """Convert UTC epoch milliseconds to Asia/Shanghai YYYY-MM-DD using integer math."""
    local_days = (ts_ms + SHANGHAI_OFFSET_MS) // MS_PER_DAY
    return (_EPOCH_DATE + timedelta(days=local_days)).isoformat()


def beijing_day_start_ms(day: date) -> int:
    """Return UTC epoch milliseconds for Asia/Shanghai day 00:00:00.000."""
    return (day - _EPOCH_DATE).days * MS_PER_DAY - SHANGHAI_OFFSET_MS


def beijing_night_window_ms(day: date) -> tuple[int, int]:
    """Return left-closed right-open [D-1 18:00, D 04:00) UTC ms window in Asia/Shanghai."""
    # Work in UTC milliseconds to avoid constructing a date before date.min.
    midnight_ms = beijing_day_start_ms(day)
    return midnight_ms - 6 * 3600 * 1000, midnight_ms + 4 * 3600 * 1000


def is_monday(day: date) -> bool:
    """Return True when the given calendar date is a Monday."""
    return day.weekday() == 0


def floor_minutes(total_seconds: int) -> int:
    """Floor summed seconds to whole minutes."""
    return total_seconds // 60


def is_within_recent_7_days(target_day: date, now_ms: int) -> bool:
    """Return True when target_day lies in [today - 6 days, today] in Asia/Shanghai."""
    today = parse_beijing_day(beijing_day_from_ms(now_ms))
    return (today - timedelta(days=6)) <= target_day <= today


def bed_duration_minutes(bed_at_ms: int | None, wake_at_ms: int | None) -> int | None:
    """Return floor((wakeAtMs - bedAtMs) / 60000), or None when either endpoint is missing."""
    if bed_at_ms is None or wake_at_ms is None:
        return None
    return (wake_at_ms - bed_at_ms) // 60_000


def average_bed_duration_minutes(durations: Iterable[int | None]) -> int | None:
    """Return floored average of non-null bed durations; never treat missing times as 0."""
    valid = [d for d in durations if d is not None]
    if not valid:
        return None
    return sum(valid) // len(valid)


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
