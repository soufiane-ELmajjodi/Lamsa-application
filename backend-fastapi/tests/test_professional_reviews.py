from __future__ import annotations

from datetime import datetime, timezone
from decimal import Decimal
from types import SimpleNamespace

from app.services.professional_ratings import (
    professional_rank_key,
    professional_rating_json,
)


def _professional(
    *,
    rating: str | None,
    count: int,
    created: datetime,
    name: str,
):
    return SimpleNamespace(
        ratingAvg=Decimal(rating) if rating is not None else None,
        ratingCount=count,
        createdAt=created,
        displayName=name,
    )


def test_professionals_are_ranked_by_stars_then_new_talents():
    now = datetime(2026, 12, 3, tzinfo=timezone.utc)
    top = _professional(
        rating="4.90", count=12, created=now, name="Top"
    )
    good = _professional(
        rating="4.20", count=3, created=now, name="Good"
    )
    new_recent = _professional(
        rating=None, count=0, created=now, name="New recent"
    )
    new_older = _professional(
        rating=None, count=0, created=datetime(2026, 1, 1, tzinfo=timezone.utc),
        name="New older",
    )

    ranked = sorted([new_older, good, new_recent, top], key=professional_rank_key)

    assert [row.displayName for row in ranked] == [
        "Top",
        "Good",
        "New recent",
        "New older",
    ]


def test_new_professionals_are_never_filtered_and_are_flagged():
    new = professional_rating_json(
        SimpleNamespace(ratingAvg=None, ratingCount=0)
    )
    rated = professional_rating_json(
        SimpleNamespace(ratingAvg=Decimal("4.75"), ratingCount=8)
    )

    assert new == {"rating": 0, "reviewCount": 0, "isNew": True}
    assert rated == {"rating": 4.75, "reviewCount": 8, "isNew": False}
