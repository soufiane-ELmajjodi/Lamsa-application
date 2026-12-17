"""Wall-clock ↔ UTC conversions, matching backend/src/utils/time.ts (luxon)."""

from __future__ import annotations

import re
from datetime import date, datetime, time, timedelta, timezone
from zoneinfo import ZoneInfo

from .errors import bad_request

ISO_DATE = re.compile(r"^\d{4}-\d{2}-\d{2}$")


def assert_iso_date(value: str) -> str:
    if not ISO_DATE.match(value or ""):
        raise bad_request(f"Date invalide : {value} (format attendu AAAA-MM-JJ).")
    try:
        date.fromisoformat(value)
    except ValueError as exc:
        raise bad_request(f"Date invalide : {value}.") from exc
    return value


def parse_iso_date(value: str) -> date:
    assert_iso_date(value)
    return date.fromisoformat(value)


def day_of_week(date_iso: str) -> int:
    """0 = Sunday … 6 = Saturday (JS getUTCDay)."""
    parsed = parse_iso_date(date_iso)
    return (parsed.weekday() + 1) % 7


def instant_at(date_iso: str, minutes_from_midnight: int, timezone_name: str) -> datetime:
    assert_iso_date(date_iso)
    parsed = date.fromisoformat(date_iso)
    hour, minute = divmod(minutes_from_midnight, 60)
    # fold=0 picks the first occurrence on a fall-back day, like luxon.
    local = datetime.combine(parsed, time(hour=hour % 24, minute=minute), tzinfo=ZoneInfo(timezone_name))
    if hour >= 24:
        local += timedelta(days=hour // 24)
    return local.astimezone(timezone.utc)


def minutes_of_day(instant: datetime, timezone_name: str) -> int:
    if instant.tzinfo is None:
        instant = instant.replace(tzinfo=timezone.utc)
    local = instant.astimezone(ZoneInfo(timezone_name))
    return local.hour * 60 + local.minute


def local_date_iso(instant: datetime, timezone_name: str) -> str:
    if instant.tzinfo is None:
        instant = instant.replace(tzinfo=timezone.utc)
    return instant.astimezone(ZoneInfo(timezone_name)).date().isoformat()


def format_minutes(minutes: int) -> str:
    return f"{minutes // 60:02d}:{minutes % 60:02d}"


def date_only(date_iso: str) -> date:
    return parse_iso_date(date_iso)


def add_days(date_iso: str, days: int) -> str:
    return (parse_iso_date(date_iso) + timedelta(days=days)).isoformat()


def now_utc() -> datetime:
    return datetime.now(timezone.utc)
