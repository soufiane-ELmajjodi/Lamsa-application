from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, Path, Query
from sqlalchemy import delete, func, or_, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..db import get_db
from ..deps import get_current_user
from ..errors import not_found
from ..models import Favorite, Salon, SalonStatus, User
from ..services.realtime import chat_hub
from ..services.visibility import public_salon_conditions
from ..timeutil import now_utc
from ..utils import data_response, iso, money, page_meta, page_response, pagination_from

router = APIRouter(tags=["Favorites"])


async def _favorite_counts(db: AsyncSession, user_id: str) -> dict:
    """Total favorites and favorites not consulted yet (heart badge)."""
    visibility = public_salon_conditions()
    total = (
        await db.scalar(
            select(func.count())
            .select_from(Favorite)
            .join(Salon, Salon.id == Favorite.salonId)
            .where(Favorite.userId == user_id, *visibility)
        )
        or 0
    )
    unseen = (
        await db.scalar(
            select(func.count())
            .select_from(Favorite)
            .join(Salon, Salon.id == Favorite.salonId)
            .where(
                Favorite.userId == user_id,
                Favorite.seenAt.is_(None),
                *visibility,
            )
        )
        or 0
    )
    return {"total": int(total), "unseenCount": int(unseen)}


async def _broadcast_favorites(db: AsyncSession, user_id: str) -> dict:
    counts = await _favorite_counts(db, user_id)
    await chat_hub.send_to_users(
        [user_id],
        {"type": "favorites.unseen", **counts},
    )
    return counts


async def _resolve_salon(
    db: AsyncSession, id_or_slug: str, *, public_only: bool = False
) -> str:
    visibility = (
        public_salon_conditions()
        if public_only
        else [Salon.status == SalonStatus.APPROVED]
    )
    salon_id = await db.scalar(
        select(Salon.id).where(
            *visibility,
            or_(Salon.id == id_or_slug, Salon.slug == id_or_slug),
        )
    )
    if salon_id is None:
        raise not_found("Salon introuvable.")
    return salon_id


@router.post("/salons/{salon_id}/favorite", status_code=201)
async def add_favorite(
    salon_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    resolved = await _resolve_salon(db, salon_id, public_only=True)
    existing = await db.scalar(
        select(Favorite).where(
            Favorite.userId == user.id, Favorite.salonId == resolved
        )
    )
    if existing is None:
        db.add(Favorite(userId=user.id, salonId=resolved))
        try:
            await db.commit()
        except IntegrityError:
            # Concurrent double-tap already inserted the same favourite.
            await db.rollback()
    counts = await _broadcast_favorites(db, user.id)
    return data_response({"salonId": resolved, "isFavorite": True, **counts})


@router.delete("/salons/{salon_id}/favorite")
async def remove_favorite(
    salon_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    # A favourite must stay removable even when the salon was suspended or
    # reverted to PENDING (it would otherwise linger forever).
    resolved = await db.scalar(
        select(Salon.id).where(
            or_(Salon.id == salon_id, Salon.slug == salon_id)
        )
    )
    if resolved is None:
        raise not_found("Salon introuvable.")
    await db.execute(
        delete(Favorite).where(
            Favorite.userId == user.id, Favorite.salonId == resolved
        )
    )
    await db.commit()
    counts = await _broadcast_favorites(db, user.id)
    return data_response({"salonId": resolved, "isFavorite": False, **counts})


@router.get("/favorites/unseen-count")
async def favorites_unseen_count(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await _favorite_counts(db, user.id))


@router.post("/favorites/seen")
async def mark_favorites_seen(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    """Consulting the favorites page clears the badge; rows are kept."""
    result = await db.execute(
        update(Favorite)
        .where(Favorite.userId == user.id, Favorite.seenAt.is_(None))
        .values(seenAt=now_utc())
    )
    await db.commit()
    counts = await _favorite_counts(db, user.id)
    await chat_hub.send_to_users(
        [user.id],
        {"type": "favorites.unseen", **counts},
    )
    return data_response({"read": int(result.rowcount or 0), **counts})


@router.get("/favorites")
async def list_favorites(
    page: int = Query(default=1, ge=1),
    limit: int = Query(default=20, ge=1, le=50),
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    page, limit, skip = pagination_from(page, limit)
    visibility = public_salon_conditions()
    total = (
        await db.scalar(
            select(func.count())
            .select_from(Favorite)
            .join(Salon, Salon.id == Favorite.salonId)
            .where(Favorite.userId == user.id, *visibility)
        )
        or 0
    )
    rows = (
        await db.scalars(
            select(Favorite)
            .join(Salon, Salon.id == Favorite.salonId)
            .options(selectinload(Favorite.salon).selectinload(Salon.city))
            .where(Favorite.userId == user.id, *visibility)
            .order_by(Favorite.createdAt.desc())
            .offset(skip)
            .limit(limit)
        )
    ).all()

    items = [
        {
            "addedAt": iso(favorite.createdAt),
            "salon": {
                "id": favorite.salon.id,
                "name": favorite.salon.name,
                "slug": favorite.salon.slug,
                "coverImage": favorite.salon.coverImage,
                "district": favorite.salon.district,
                "audience": favorite.salon.audience.value,
                "ratingAvg": (
                    str(favorite.salon.ratingAvg)
                    if favorite.salon.ratingAvg is not None
                    else None
                ),
                "ratingCount": favorite.salon.ratingCount,
                "minPrice": money(favorite.salon.minPrice),
                "rating": money(favorite.salon.ratingAvg) or 0,
                "city": {
                    "id": favorite.salon.city.id,
                    "name": favorite.salon.city.name,
                },
            },
        }
        for favorite in rows
    ]
    return page_response(items, page, limit, int(total))
