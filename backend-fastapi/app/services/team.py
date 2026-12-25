"""Business-plan employee accounts, weekly schedules and booking assignment."""

from __future__ import annotations

from datetime import datetime, timezone
from typing import Optional

from sqlalchemy import delete, or_, select, text
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..errors import bad_request, conflict, not_found
from ..ids import cuid
from ..models import (
    AvailabilityException,
    Booking,
    BookingStatus,
    OpeningHour,
    Professional,
    ProfessionalSchedule,
    ProfessionalService,
    Role,
    Service,
    User,
)
from ..schemas.auth import normalize_moroccan_phone
from ..security import hash_password
from ..services.salons import assert_salon_access
from ..timeutil import day_of_week, local_date_iso, minutes_of_day
from ..utils import iso


def _now() -> datetime:
    return datetime.now(timezone.utc)


def schedule_json(row: ProfessionalSchedule) -> dict:
    return {
        "id": row.id,
        "professionalId": row.professionalId,
        "dayOfWeek": row.dayOfWeek,
        "isClosed": row.isClosed,
        "opensAtMinutes": row.opensAtMinutes,
        "closesAtMinutes": row.closesAtMinutes,
    }


def employee_json(row: Professional, include_schedule: bool = False) -> dict:
    payload = {
        "id": row.id,
        "salonId": row.salonId,
        "userId": row.userId,
        "displayName": row.displayName,
        "title": row.title,
        "bio": row.bio,
        "avatarUrl": row.avatarUrl,
        "isActive": row.isActive,
        "hasLogin": row.userId is not None,
        "email": row.user.email if row.user is not None else None,
        "phone": row.user.phone if row.user is not None else None,
        "accountActive": row.user.isActive if row.user is not None else None,
        "isOwner": row.user is not None and row.user.role == Role.SALON_OWNER,
        "services": [
            {"id": service.id, "name": service.name, "price": float(service.price)}
            for service in sorted(row.services, key=lambda item: item.name)
        ],
        "createdAt": iso(row.createdAt),
    }
    if include_schedule:
        payload["schedule"] = [
            schedule_json(item)
            for item in sorted(row.schedules, key=lambda item: item.dayOfWeek)
        ]
    return payload


async def _load_employee(
    db: AsyncSession, user: User, professional_id: str
) -> Professional:
    row = await db.scalar(
        select(Professional)
        .options(
            selectinload(Professional.user),
            selectinload(Professional.services),
            selectinload(Professional.schedules),
        )
        .where(Professional.id == professional_id)
        .execution_options(populate_existing=True)
    )
    if row is None:
        raise not_found("Employé introuvable.")
    await assert_salon_access(db, row.salonId, user)
    return row


async def list_employees(
    db: AsyncSession, user: User, salon_id: str
) -> list[dict]:
    salon = await assert_salon_access(db, salon_id, user)
    rows = (
        await db.scalars(
            select(Professional)
            .options(
                selectinload(Professional.user),
                selectinload(Professional.services),
                selectinload(Professional.schedules),
            )
            .where(Professional.salonId == salon.id)
            .order_by(Professional.createdAt.asc())
        )
    ).all()
    return [employee_json(row, include_schedule=True) for row in rows]


async def _link_services(
    db: AsyncSession, salon_id: str, professional_id: str, service_ids: list[str]
) -> None:
    unique_ids = list(dict.fromkeys(service_ids))
    if not unique_ids:
        return
    services = (
        await db.scalars(
            select(Service.id).where(
                Service.id.in_(unique_ids), Service.salonId == salon_id
            )
        )
    ).all()
    if len(services) != len(unique_ids):
        raise conflict("Une des prestations n’appartient pas à ce salon.")
    for service_id in services:
        db.add(ProfessionalService(professionalId=professional_id, serviceId=service_id))


async def create_employee(
    db: AsyncSession, user: User, salon_id: str, payload
) -> dict:
    salon = await assert_salon_access(db, salon_id, user)
    email = payload.email.strip().lower()
    existing_email = await db.scalar(select(User.id).where(User.email == email))
    if existing_email is not None:
        raise conflict("Cette adresse e-mail est déjà utilisée.")
    phone = None
    if payload.phone:
        phone = normalize_moroccan_phone(payload.phone)
        if phone is None:
            raise bad_request("Numéro marocain invalide (ex. 0612345678)")
        existing_phone = await db.scalar(select(User.id).where(User.phone == phone))
        if existing_phone is not None:
            raise conflict("Ce numéro de téléphone est déjà utilisé.")

    account = User(
        id=cuid(),
        fullName=payload.displayName,
        email=email,
        phone=phone,
        passwordHash=hash_password(payload.password),
        role=Role.PROFESSIONAL,
        isActive=True,
        emailVerifiedAt=_now(),
        phoneVerifiedAt=_now() if phone else None,
    )
    professional = Professional(
        id=cuid(),
        salonId=salon.id,
        userId=account.id,
        displayName=payload.displayName,
        title=payload.title,
        bio=payload.bio,
        avatarUrl=payload.avatarUrl,
        isActive=True,
    )
    db.add(account)
    db.add(professional)
    await db.flush()
    await _link_services(db, salon.id, professional.id, payload.serviceIds)
    await db.commit()
    return employee_json(await _load_employee(db, user, professional.id), True)


async def update_employee(
    db: AsyncSession, user: User, professional_id: str, payload
) -> dict:
    row = await _load_employee(db, user, professional_id)
    if payload.displayName is not None:
        name = payload.displayName.strip()
        if len(name) < 2:
            raise bad_request("Nom invalide.")
        row.displayName = name
        if row.user is not None and row.user.role == Role.PROFESSIONAL:
            row.user.fullName = name
    if payload.title is not None:
        row.title = payload.title or None
    if payload.isActive is not None:
        # Never let the team screen disable the salon owner's own login.
        if row.user is not None and row.user.role == Role.PROFESSIONAL:
            row.user.isActive = payload.isActive
        row.isActive = payload.isActive
    await db.commit()
    return employee_json(await _load_employee(db, user, professional_id), True)


async def list_schedules(
    db: AsyncSession, user: User, salon_id: str
) -> dict:
    salon = await assert_salon_access(db, salon_id, user)
    salon_hours = (
        await db.scalars(
            select(OpeningHour)
            .where(OpeningHour.salonId == salon.id)
            .order_by(OpeningHour.dayOfWeek.asc())
        )
    ).all()
    fallback = [
        {
            "dayOfWeek": row.dayOfWeek,
            "isClosed": row.isClosed,
            "opensAtMinutes": row.opensAtMinutes,
            "closesAtMinutes": row.closesAtMinutes,
        }
        for row in salon_hours
    ] or [
        # Same 24/7 default as availability until the owner saves real hours.
        {
            "dayOfWeek": day,
            "isClosed": False,
            "opensAtMinutes": 0,
            "closesAtMinutes": 24 * 60,
        }
        for day in range(7)
    ]
    employees = await list_employees(db, user, salon_id)
    return {"salonFallback": fallback, "employees": employees}


async def replace_schedule(
    db: AsyncSession, user: User, professional_id: str, entries: list
) -> list[dict]:
    row = await _load_employee(db, user, professional_id)
    days = [entry.dayOfWeek for entry in entries]
    if len(set(days)) != len(days):
        raise conflict("Un seul horaire par jour de la semaine.")
    for entry in entries:
        if not entry.isClosed and entry.opensAtMinutes >= entry.closesAtMinutes:
            raise bad_request("L’heure de fermeture doit être après l’ouverture.")
    await db.execute(
        delete(ProfessionalSchedule).where(
            ProfessionalSchedule.professionalId == professional_id
        )
    )
    for entry in entries:
        db.add(
            ProfessionalSchedule(
                id=cuid(),
                professionalId=professional_id,
                dayOfWeek=entry.dayOfWeek,
                isClosed=entry.isClosed,
                opensAtMinutes=entry.opensAtMinutes,
                closesAtMinutes=entry.closesAtMinutes,
            )
        )
    await db.commit()
    refreshed = await _load_employee(db, user, professional_id)
    return [schedule_json(item) for item in refreshed.schedules]


async def self_schedule(db: AsyncSession, user_id: str) -> dict:
    row = await db.scalar(
        select(Professional)
        .options(selectinload(Professional.schedules), selectinload(Professional.salon))
        .where(Professional.userId == user_id)
    )
    if row is None:
        raise not_found("Aucun profil professionnel n’est lié à ce compte.")
    salon_hours = (
        await db.scalars(
            select(OpeningHour)
            .where(OpeningHour.salonId == row.salonId)
            .order_by(OpeningHour.dayOfWeek.asc())
        )
    ).all()
    fallback = [
        {
            "dayOfWeek": item.dayOfWeek,
            "isClosed": item.isClosed,
            "opensAtMinutes": item.opensAtMinutes,
            "closesAtMinutes": item.closesAtMinutes,
        }
        for item in salon_hours
    ] or [
        # Same 24/7 default as availability until the owner saves real hours.
        {
            "dayOfWeek": day,
            "isClosed": False,
            "opensAtMinutes": 0,
            "closesAtMinutes": 24 * 60,
        }
        for day in range(7)
    ]
    return {
        "professional": {
            "id": row.id,
            "displayName": row.displayName,
            "salonName": row.salon.name,
        },
        "hours": [schedule_json(item) for item in sorted(row.schedules, key=lambda item: item.dayOfWeek)]
        or fallback,
        "usingSalonHours": not row.schedules,
    }


async def assign_booking(
    db: AsyncSession, user: User, booking_id: str, professional_id: str
) -> dict:
    from . import bookings as bookings_service

    booking = await db.scalar(
        select(Booking).where(Booking.id == booking_id).with_for_update()
    )
    if booking is None:
        raise not_found("Réservation introuvable.")
    salon = await assert_salon_access(db, booking.salonId, user)
    professional = await db.scalar(
        select(Professional)
        .options(
            selectinload(Professional.user),
            selectinload(Professional.schedules),
            selectinload(Professional.services),
        )
        .where(
            Professional.id == professional_id,
            Professional.salonId == booking.salonId,
            Professional.isActive.is_(True),
        )
    )
    if professional is None:
        raise conflict("Cet employé n’appartient pas à ce salon.")
    if professional.user is not None and not professional.user.isActive:
        raise conflict("Le compte de cet employé est désactivé.")
    if booking.status not in (BookingStatus.PENDING, BookingStatus.CONFIRMED):
        raise conflict("Cette réservation ne peut plus être réassignée.")
    if professional.services and booking.serviceId not in {
        service.id for service in professional.services
    }:
        raise conflict("Cet employé ne réalise pas cette prestation.")

    if professional.id != booking.professionalId:
        await _assert_assignable(db, salon, professional, booking)
        # Same per-professional advisory lock as booking creation: two
        # concurrent assignments to the same employee serialize here.
        await db.execute(
            text("SELECT pg_advisory_xact_lock(hashtext(:key))"),
            {"key": f"booking:{professional.id}"},
        )

    overlap = await db.scalar(
        select(Booking.id).where(
            Booking.professionalId == professional.id,
            Booking.id != booking.id,
            Booking.status.in_((BookingStatus.PENDING, BookingStatus.CONFIRMED)),
            Booking.startAt < booking.endAt,
            Booking.endAt > booking.startAt,
        )
    )
    if overlap is not None:
        raise conflict("Cet employé a déjà une réservation sur ce créneau.")

    booking.professionalId = professional.id
    await db.commit()
    return bookings_service.booking_dto(
        await bookings_service._load_booking(db, booking_id)
    )


async def _assert_assignable(
    db: AsyncSession,
    salon,  # noqa: ANN001 - Salon
    professional: Professional,
    booking: Booking,
) -> None:
    """Check the employee's exceptions and schedule (or salon hours)."""
    from datetime import date as _date

    local_date = local_date_iso(booking.startAt, salon.timezone)
    local_day = day_of_week(local_date)
    exceptions = (
        await db.scalars(
            select(AvailabilityException).where(
                AvailabilityException.salonId == booking.salonId,
                AvailabilityException.date == _date.fromisoformat(local_date),
                or_(
                    AvailabilityException.professionalId.is_(None),
                    AvailabilityException.professionalId == professional.id,
                ),
            )
        )
    ).all()
    salon_exc = next(
        (e for e in exceptions if e.professionalId is None), None
    )
    staff_exc = next(
        (e for e in exceptions if e.professionalId == professional.id), None
    )
    unavailable = conflict("Cet employé n’est pas disponible sur ce créneau.")
    if (salon_exc is not None and salon_exc.isClosed) or (
        staff_exc is not None and staff_exc.isClosed
    ):
        raise unavailable

    weekly = None
    if professional.schedules:
        weekly = next(
            (item for item in professional.schedules if item.dayOfWeek == local_day),
            None,
        )
    else:
        salon_hours = (
            await db.scalars(
                select(OpeningHour).where(OpeningHour.salonId == booking.salonId)
            )
        ).all()
        if salon_hours:
            weekly = next(
                (row for row in salon_hours if row.dayOfWeek == local_day), None
            )

    has_open_exception = (
        salon_exc is not None and not salon_exc.isClosed
    ) or (staff_exc is not None and not staff_exc.isClosed)
    if not has_open_exception and (weekly is None or weekly.isClosed):
        raise unavailable

    def first(*values):
        for value in values:
            if value is not None:
                return value
        return None

    opens = first(
        staff_exc.opensAtMinutes if staff_exc is not None else None,
        salon_exc.opensAtMinutes if salon_exc is not None else None,
        weekly.opensAtMinutes if weekly is not None else None,
        0,
    )
    closes = first(
        staff_exc.closesAtMinutes if staff_exc is not None else None,
        salon_exc.closesAtMinutes if salon_exc is not None else None,
        weekly.closesAtMinutes if weekly is not None else None,
        24 * 60,
    )
    if opens >= closes:
        raise unavailable
    start_minutes = minutes_of_day(booking.startAt, salon.timezone)
    end_minutes = minutes_of_day(booking.endAt, salon.timezone)
    if end_minutes == 0 and start_minutes != 0:
        end_minutes = 24 * 60
    if start_minutes < opens or end_minutes > closes:
        raise unavailable
