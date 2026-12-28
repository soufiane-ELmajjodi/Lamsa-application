from __future__ import annotations

from datetime import date
from typing import Optional

from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..errors import conflict, not_found
from ..ids import cuid
from ..models import AvailabilityException, OpeningHour, Salon, User
from ..schemas.hours import ExceptionIn, HoursEntry
from ..services.salons import assert_salon_access
from ..timeutil import parse_iso_date
from ..utils import iso
from .visibility import public_salon_conditions


def opening_hour_json(row: OpeningHour) -> dict:
    return {
        "id": row.id,
        "salonId": row.salonId,
        "dayOfWeek": row.dayOfWeek,
        "isClosed": row.isClosed,
        "opensAtMinutes": row.opensAtMinutes,
        "closesAtMinutes": row.closesAtMinutes,
        "createdAt": iso(row.createdAt),
        "updatedAt": iso(row.updatedAt),
    }


def exception_json(row: AvailabilityException, include_professional: bool = False) -> dict:
    payload = {
        "id": row.id,
        "salonId": row.salonId,
        "professionalId": row.professionalId,
        "date": f"{row.date.isoformat()}T00:00:00.000Z",
        "isClosed": row.isClosed,
        "opensAtMinutes": row.opensAtMinutes,
        "closesAtMinutes": row.closesAtMinutes,
        "reason": row.reason,
        "createdAt": iso(row.createdAt),
    }
    if include_professional:
        payload["professional"] = (
            {"id": row.professional.id, "displayName": row.professional.displayName}
            if row.professional is not None
            else None
        )
    return payload


DEFAULT_OPEN_MINUTES = 0
DEFAULT_CLOSE_MINUTES = 24 * 60


def _default_hours_json(salon: Salon) -> list[dict]:
    """Default bookable week (24/7) until the owner saves real opening hours."""
    return [
        {
            "id": None,
            "salonId": salon.id,
            "dayOfWeek": day,
            "isClosed": False,
            "opensAtMinutes": DEFAULT_OPEN_MINUTES,
            "closesAtMinutes": DEFAULT_CLOSE_MINUTES,
            "createdAt": None,
            "updatedAt": None,
        }
        for day in range(7)
    ]


async def public_opening_hours(db: AsyncSession, salon_id_or_slug: str) -> dict:
    salon = await db.scalar(
        select(Salon).where(
            *public_salon_conditions(),
            (Salon.id == salon_id_or_slug) | (Salon.slug == salon_id_or_slug),
        )
    )
    if salon is None:
        raise not_found("Salon introuvable.")
    hours = (
        await db.scalars(
            select(OpeningHour)
            .where(OpeningHour.salonId == salon.id)
            .order_by(OpeningHour.dayOfWeek.asc())
        )
    ).all()
    return {
        "timezone": salon.timezone,
        "hours": [opening_hour_json(row) for row in hours]
        or _default_hours_json(salon),
    }


async def owner_opening_hours(
    db: AsyncSession, user: User, salon_id: str
) -> dict:
    salon = await assert_salon_access(db, salon_id, user)
    hours = (
        await db.scalars(
            select(OpeningHour)
            .where(OpeningHour.salonId == salon.id)
            .order_by(OpeningHour.dayOfWeek.asc())
        )
    ).all()
    # The owner sees only what they actually saved. The 24/7 public fallback
    # is a client-side default, not opening hours the professional chose.
    return {"timezone": salon.timezone, "hours": [opening_hour_json(row) for row in hours]}


async def replace_opening_hours(
    db: AsyncSession, user: User, salon_id: str, entries: list[HoursEntry]
) -> dict:
    salon = await assert_salon_access(db, salon_id, user)
    days = [entry.dayOfWeek for entry in entries]
    if len(set(days)) != len(days):
        raise conflict("Un seul horaire par jour de la semaine.")

    await db.execute(delete(OpeningHour).where(OpeningHour.salonId == salon.id))
    for entry in entries:
        db.add(
            OpeningHour(
                id=cuid(),
                salonId=salon.id,
                dayOfWeek=entry.dayOfWeek,
                isClosed=entry.isClosed,
                opensAtMinutes=entry.opensAtMinutes,
                closesAtMinutes=entry.closesAtMinutes,
            )
        )
    await db.commit()

    saved = (
        await db.scalars(
            select(OpeningHour)
            .where(OpeningHour.salonId == salon.id)
            .order_by(OpeningHour.dayOfWeek.asc())
        )
    ).all()
    return {"timezone": salon.timezone, "hours": [opening_hour_json(row) for row in saved]}


async def list_owner_exceptions(
    db: AsyncSession,
    user: User,
    salon_id: str,
    date_from: Optional[str],
    date_to: Optional[str],
) -> list[dict]:
    salon = await assert_salon_access(db, salon_id, user)
    filters = [AvailabilityException.salonId == salon.id]
    if date_from:
        filters.append(AvailabilityException.date >= parse_iso_date(date_from))
    if date_to:
        filters.append(AvailabilityException.date <= parse_iso_date(date_to))

    rows = (
        await db.scalars(
            select(AvailabilityException)
            .options(selectinload(AvailabilityException.professional))
            .where(*filters)
            .order_by(AvailabilityException.date.asc())
        )
    ).all()
    return [exception_json(row, include_professional=True) for row in rows]


async def create_owner_exception(
    db: AsyncSession, user: User, salon_id: str, payload: ExceptionIn
) -> dict:
    salon = await assert_salon_access(db, salon_id, user)

    if payload.professionalId:
        from ..models import Professional

        professional = await db.scalar(
            select(Professional.id).where(
                Professional.id == payload.professionalId,
                Professional.salonId == salon.id,
            )
        )
        if professional is None:
            raise conflict("Ce professionnel n’appartient pas à ce salon.")

    existing = await db.scalar(
        select(AvailabilityException.id).where(
            AvailabilityException.salonId == salon.id,
            AvailabilityException.professionalId == (payload.professionalId or None),
            AvailabilityException.date == parse_iso_date(payload.date),
        )
    )
    if existing is not None:
        raise conflict("Une exception existe déjà pour cette date.")

    row = AvailabilityException(
        id=cuid(),
        salonId=salon.id,
        professionalId=payload.professionalId or None,
        date=parse_iso_date(payload.date),
        isClosed=payload.isClosed,
        opensAtMinutes=payload.opensAtMinutes,
        closesAtMinutes=payload.closesAtMinutes,
        reason=payload.reason,
    )
    db.add(row)
    await db.commit()
    await db.refresh(row)
    return exception_json(row)


async def delete_exception(db: AsyncSession, user: User, exception_id: str) -> None:
    row = await db.scalar(
        select(AvailabilityException).where(AvailabilityException.id == exception_id)
    )
    if row is None:
        raise not_found("Exception introuvable.")
    await assert_salon_access(db, row.salonId, user)
    await db.delete(row)
    await db.commit()
