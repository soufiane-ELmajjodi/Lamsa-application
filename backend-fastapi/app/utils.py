from __future__ import annotations

import math
import re
import unicodedata
from datetime import date, datetime, timezone
from decimal import Decimal
from typing import Any, Optional

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

MAX_PAGE_SIZE = 100


def iso(value: Optional[datetime]) -> Optional[str]:
    """JS-compatible ISO timestamp: 2026-10-19T23:16:24.366Z."""
    if value is None:
        return None
    if value.tzinfo is None:
        value = value.replace(tzinfo=timezone.utc)
    return value.astimezone(timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")


def iso_date(value: Optional[date]) -> Optional[str]:
    return value.isoformat() if value is not None else None


def js_number(value: Any) -> Optional[float]:
    """Serialises like JavaScript: 50.0 → 50, 4.5 → 4.5."""
    if value is None:
        return None
    number = float(value)
    return int(number) if number.is_integer() else number


def money(value: Any) -> Optional[float]:
    return js_number(value)


def money_or_zero(value: Any) -> float:
    result = money(value)
    return result if result is not None else 0.0


def round_money(value: float) -> float:
    return round(value * 100) / 100


def pagination_from(page: Any = None, limit: Any = None) -> tuple[int, int, int]:
    try:
        page_number = max(1, int(page))
    except (TypeError, ValueError):
        page_number = 1
    try:
        limit_number = int(limit)
    except (TypeError, ValueError):
        limit_number = 20
    limit_number = min(MAX_PAGE_SIZE, max(1, limit_number))
    return page_number, limit_number, (page_number - 1) * limit_number


def page_meta(page: int, limit: int, total: int) -> dict[str, Any]:
    total_pages = max(1, math.ceil(total / limit)) if limit else 1
    return {
        "page": page,
        "limit": limit,
        "total": total,
        "totalPages": total_pages,
        "hasNext": page < total_pages,
    }


def page_response(items: list[Any], page: int, limit: int, total: int) -> dict[str, Any]:
    return {"data": items, "meta": page_meta(page, limit, total)}


def data_response(data: Any) -> dict[str, Any]:
    return {"data": data}


def slugify(value: str) -> str:
    normalized = unicodedata.normalize("NFD", value)
    without_marks = "".join(ch for ch in normalized if unicodedata.category(ch) != "Mn")
    slug = re.sub(r"[^a-z0-9]+", "-", without_marks.lower()).strip("-")
    return slug[:80]


async def unique_slug(
    db: AsyncSession,
    model: Any,
    base: str,
    *,
    exclude_id: Optional[str] = None,
) -> str:
    root = slugify(base) or "item"
    candidate = root
    suffix = 2
    while True:
        query = select(model.id).where(model.slug == candidate)
        if exclude_id is not None:
            query = query.where(model.id != exclude_id)
        exists = await db.scalar(query)
        if exists is None:
            return candidate
        suffix_text = f"-{suffix}"
        # Truncate the root, never the suffix: for an 80-char root, cutting the
        # whole candidate back to 80 chars would drop "-2" and loop forever.
        candidate = f"{root[: 80 - len(suffix_text)]}{suffix_text}"
        suffix += 1
