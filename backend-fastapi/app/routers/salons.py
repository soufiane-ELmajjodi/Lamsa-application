from __future__ import annotations

from typing import Annotated, Optional

from fastapi import APIRouter, Depends, Path, Query, Response
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from ..db import get_db
from ..deps import get_current_user, get_optional_user, require_roles
from ..models import Role, Salon, User
from ..schemas.salons import AddSalonImageIn, CreateSalonIn, SalonListQuery, UpdateSalonIn
from ..services import salons as salons_service
from ..services import subscriptions as subscriptions_service
from ..subscription_deps import active_professional, require_plan_feature
from ..utils import data_response, page_response

router = APIRouter(prefix="/salons", tags=["Salons"])

owner_guard = require_roles(Role.SALON_OWNER, Role.ADMIN)


@router.get("")
async def list_salons(
    query: Annotated[SalonListQuery, Query()],
    db: AsyncSession = Depends(get_db),
) -> dict:
    result = await salons_service.list_salons(db, query)
    return page_response(result["items"], result["meta"]["page"], result["meta"]["limit"], result["meta"]["total"])


@router.get("/{salon_id}")
async def get_salon(
    salon_id: Annotated[str, Path(min_length=1)],
    user: Optional[User] = Depends(get_optional_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await salons_service.get_public_salon(db, salon_id, user.id if user else None)
    )


@router.get("/{salon_id}/services")
async def get_salon_services(
    salon_id: Annotated[str, Path(min_length=1)],
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await salons_service.get_salon_services(db, salon_id))


@router.get("/{salon_id}/reviews")
async def get_salon_reviews(
    salon_id: Annotated[str, Path(min_length=1)],
    page: int = Query(default=1, ge=1),
    limit: int = Query(default=20, ge=1, le=50),
    db: AsyncSession = Depends(get_db),
) -> dict:
    result = await salons_service.list_salon_reviews(db, salon_id, page, limit)
    return page_response(result["items"], result["meta"]["page"], result["meta"]["limit"], result["meta"]["total"])


@router.post("", status_code=201)
async def create_salon(
    payload: CreateSalonIn,
    user: User = Depends(active_professional),
    db: AsyncSession = Depends(get_db),
) -> dict:
    existing = (
        await db.scalar(
            select(func.count())
            .select_from(Salon)
            .where(Salon.ownerId == user.id)
        )
        or 0
    )
    if existing >= 1:
        # The first establishment belongs to every active professional;
        # additional branches are the BUSINESS multi_branch feature.
        await subscriptions_service.require_feature(db, user, "multi_branch")
    salon = await salons_service.create_salon(db, user.id, payload)
    salon["message"] = "Salon créé."
    return data_response(salon)


@router.patch("/{salon_id}")
async def update_salon(
    salon_id: Annotated[str, Path(min_length=1)],
    payload: UpdateSalonIn,
    user: User = Depends(active_professional),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await salons_service.update_salon(db, user.id, salon_id, payload))


@router.post("/{salon_id}/images", status_code=201)
async def add_salon_image(
    salon_id: Annotated[str, Path(min_length=1)],
    payload: AddSalonImageIn,
    user: User = Depends(active_professional),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await salons_service.add_salon_image(
            db, user.id, salon_id, payload.url, payload.position
        )
    )


@router.delete("/{salon_id}/images/{image_id}", status_code=204)
async def delete_salon_image(
    salon_id: Annotated[str, Path(min_length=1)],
    image_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(active_professional),
    db: AsyncSession = Depends(get_db),
) -> Response:
    await salons_service.delete_salon_image(db, user.id, salon_id, image_id)
    return Response(status_code=204)
