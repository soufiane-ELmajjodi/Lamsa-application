from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, Path, Query
from sqlalchemy.ext.asyncio import AsyncSession

from ..db import get_db
from ..deps import get_current_user, require_roles
from ..models import Role, User
from ..schemas.bookings import (
    CreateBookingIn,
    MyBookingsQuery,
    OwnerBookingsQuery,
    UpdateBookingStatusIn,
)
from ..services import bookings as bookings_service
from ..subscription_deps import active_employee
from ..utils import data_response, page_response

client_router = APIRouter(prefix="/bookings", tags=["Bookings"])


@client_router.post("", status_code=201)
async def create_booking(
    payload: CreateBookingIn,
    user: User = Depends(require_roles(Role.CLIENT)),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await bookings_service.create_booking(
            db,
            client_id=user.id,
            client_role=user.role,
            salon_id=payload.salonId,
            service_id=payload.serviceId,
            professional_id=payload.professionalId,
            start_at=payload.startAt,
            notes=payload.notes,
        )
    )


@client_router.get("/me")
async def my_bookings(
    query: Annotated[MyBookingsQuery, Query()],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    result = await bookings_service.list_my_bookings(
        db, user.id, query.scope, query.status, query.page, query.limit
    )
    meta = result["meta"]
    return page_response(result["items"], meta["page"], meta["limit"], meta["total"])


@client_router.get("/{booking_id}")
async def get_booking(
    booking_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await bookings_service.get_booking_for_user(db, booking_id, user)
    )


@client_router.patch("/{booking_id}/cancel")
async def cancel_booking(
    booking_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await bookings_service.cancel_booking(db, booking_id, user))


owner_router = APIRouter(prefix="/owner", tags=["Owner"])
owner_guard = require_roles(Role.SALON_OWNER, Role.ADMIN)


@owner_router.get("/bookings")
async def owner_bookings(
    query: Annotated[OwnerBookingsQuery, Query()],
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    result = await bookings_service.list_owner_bookings(db, user.id, query)
    meta = result["meta"]
    return page_response(result["items"], meta["page"], meta["limit"], meta["total"])


@owner_router.patch("/bookings/{booking_id}/status")
async def owner_update_status(
    booking_id: Annotated[str, Path(min_length=1)],
    payload: UpdateBookingStatusIn,
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await bookings_service.update_booking_status_as_owner(
            db, user.id, booking_id, payload.status
        )
    )


professional_router = APIRouter(prefix="/professional", tags=["Professional"])
@professional_router.get("/bookings")
async def professional_bookings(
    query: Annotated[MyBookingsQuery, Query()],
    user: User = Depends(active_employee),
    db: AsyncSession = Depends(get_db),
) -> dict:
    result = await bookings_service.list_professional_bookings(
        db, user.id, query.status, query.page, query.limit
    )
    meta = result["meta"]
    return page_response(result["items"], meta["page"], meta["limit"], meta["total"])
