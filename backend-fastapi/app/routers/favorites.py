from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, Path, Query
from sqlalchemy import delete, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..db import get_db
from ..deps import get_current_user
from ..errors import not_found
from ..models import Favorite, Salon, SalonStatus, User
from ..services.visibility import public_salon_conditions
from ..utils import data_response, iso, money, page_meta, page_response, pagination_from

router = APIRouter(tags=["Favorites"])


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
        await db.commit()
    return data_response({"salonId": resolved, "isFavorite": True})


@router.delete("/salons/{salon_id}/favorite")
async def remove_favorite(
    salon_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    resolved = await _resolve_salon(db, salon_id)
    await db.execute(
        delete(Favorite).where(
            Favorite.userId == user.id, Favorite.salonId == resolved
        )
    )
    await db.commit()
    return data_response({"salonId": resolved, "isFavorite": False})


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
