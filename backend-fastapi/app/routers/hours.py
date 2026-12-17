from __future__ import annotations

from typing import Annotated, Optional

from fastapi import APIRouter, Depends, Path, Query, Response
from sqlalchemy.ext.asyncio import AsyncSession

from ..db import get_db
from ..deps import require_roles
from ..subscription_deps import active_professional
from ..models import Role, User
from ..schemas.hours import ExceptionIn, ReplaceHoursIn
from ..services import hours as hours_service
from ..utils import data_response

ISO_DATE_PATTERN = r"^\d{4}-\d{2}-\d{2}$"

public_router = APIRouter(prefix="/salons", tags=["OpeningHours"])


@public_router.get("/salons/{salon_id}/opening-hours")
async def opening_hours_legacy_path(
    salon_id: Annotated[str, Path(min_length=1)],
    db: AsyncSession = Depends(get_db),
) -> dict:
    """Actual Express path (the router is mounted with a duplicated `/salons`)."""
    return data_response(await hours_service.public_opening_hours(db, salon_id))


@public_router.get("/{salon_id}/opening-hours")
async def opening_hours(
    salon_id: Annotated[str, Path(min_length=1)],
    db: AsyncSession = Depends(get_db),
) -> dict:
    """Documented path, exposed as a compatible alias."""
    return data_response(await hours_service.public_opening_hours(db, salon_id))


owner_router = APIRouter(prefix="/owner", tags=["Owner"])
owner_guard = require_roles(Role.SALON_OWNER, Role.ADMIN)


@owner_router.get("/salons/{salon_id}/opening-hours")
async def owner_opening_hours(
    salon_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await hours_service.owner_opening_hours(db, user, salon_id)
    )


@owner_router.put("/salons/{salon_id}/opening-hours")
async def replace_opening_hours(
    salon_id: Annotated[str, Path(min_length=1)],
    payload: ReplaceHoursIn,
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await hours_service.replace_opening_hours(db, user, salon_id, payload.hours)
    )


@owner_router.get("/salons/{salon_id}/exceptions")
async def list_exceptions(
    salon_id: Annotated[str, Path(min_length=1)],
    from_: Optional[str] = Query(default=None, alias="from", pattern=ISO_DATE_PATTERN),
    to: Optional[str] = Query(default=None, pattern=ISO_DATE_PATTERN),
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await hours_service.list_owner_exceptions(db, user, salon_id, from_, to)
    )


@owner_router.post("/salons/{salon_id}/exceptions", status_code=201)
async def create_exception(
    salon_id: Annotated[str, Path(min_length=1)],
    payload: ExceptionIn,
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await hours_service.create_owner_exception(db, user, salon_id, payload)
    )


@owner_router.delete("/exceptions/{exception_id}", status_code=204)
async def delete_exception(
    exception_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(active_professional),
    db: AsyncSession = Depends(get_db),
) -> Response:
    await hours_service.delete_exception(db, user, exception_id)
    return Response(status_code=204)
