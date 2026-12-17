"""Professional rating aggregates, ranking and shared JSON helpers."""

from __future__ import annotations

from decimal import Decimal, ROUND_HALF_UP
from typing import Any

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from ..models import Professional, Review
from ..utils import money


def professional_rank_key(row: Professional) -> tuple:
    """Rated professionals first (stars desc), then new talents (newest first).

    Unreviewed professionals are never filtered out: they are ranked after the
    rated ones and surfaced with an ``isNew`` badge in the app.
    """
    rated = row.ratingCount > 0 and row.ratingAvg is not None
    created = row.createdAt.timestamp() if row.createdAt is not None else 0.0
    return (
        0 if rated else 1,
        -float(row.ratingAvg) if rated else 0.0,
        -int(row.ratingCount or 0),
        -created,
        (row.displayName or "").lower(),
    )


def professional_rating_json(row: Professional) -> dict[str, Any]:
    return {
        "rating": money(row.ratingAvg) or 0,
        "reviewCount": int(row.ratingCount or 0),
        "isNew": int(row.ratingCount or 0) == 0,
    }


async def recalculate_professional_rating(
    db: AsyncSession, professional_id: str
) -> None:
    row = (
        await db.execute(
            select(func.avg(Review.rating), func.count())
            .select_from(Review)
            .where(
                Review.professionalId == professional_id,
                Review.isPublished.is_(True),
            )
        )
    ).first()
    average, total = row if row is not None else (None, 0)

    professional = await db.scalar(
        select(Professional).where(Professional.id == professional_id)
    )
    if professional is None:
        return
    if average is None:
        professional.ratingAvg = None
        professional.ratingCount = 0
    else:
        professional.ratingAvg = Decimal(str(average)).quantize(
            Decimal("0.01"), rounding=ROUND_HALF_UP
        )
        professional.ratingCount = int(total)
