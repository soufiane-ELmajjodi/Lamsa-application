from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timezone
from typing import Optional

from sqlalchemy import and_, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from ..config import settings
from ..errors import bad_request, conflict, not_found
from ..models import (
    AvailabilityException,
    Booking,
    BookingStatus,
    OpeningHour,
    Professional,
    ProfessionalSchedule,
    ProfessionalService,
    Salon,
    Service,
    User,
)
from ..timeutil import (
    add_days,
    date_only,
    day_of_week,
    format_minutes,
    instant_at,
    local_date_iso,
    minutes_of_day,
    now_utc,
)
from ..utils import iso, money
from .visibility import public_salon_conditions

BLOCKING_STATUSES = (BookingStatus.PENDING, BookingStatus.CONFIRMED)


@dataclass
class OpeningWindow:
    day_of_week: int
    is_closed: bool
    opens_at_minutes: int
    closes_at_minutes: int


@dataclass
class DateException:
    date: str
    professional_id: Optional[str]
    is_closed: bool
    opens_at_minutes: Optional[int]
    closes_at_minutes: Optional[int]


@dataclass
class BusyInterval:
    start_at: datetime
    end_at: datetime


@dataclass
class SlotContext:
    timezone: str
    date_iso: str
    day_of_week: int
    opening_hours: list[OpeningWindow]
    exceptions: list[DateException]
    duration_minutes: int
    granularity_minutes: int
    busy: list[BusyInterval]
    now: datetime
    min_lead_time_minutes: int
    buffer_minutes: int = 0


@dataclass
class AvailabilityContext:
    salon_id: str
    salon_name: str
    salon_slug: str
    timezone: str
    service_id: str
    service_name: str
    service_price: float
    service_duration: int
    date_iso: str
    opening_hours: list[OpeningWindow]
    exceptions: list[DateException]
    busy: list[BusyInterval]


def intervals_overlap(a_start: datetime, a_end: datetime, b_start: datetime, b_end: datetime) -> bool:
    return a_start < b_end and b_start < a_end


def effective_window(ctx: SlotContext) -> Optional[tuple[int, int]]:
    weekly = next((w for w in ctx.opening_hours if w.day_of_week == ctx.day_of_week), None)

    salon_exception = next(
        (e for e in ctx.exceptions if e.date == ctx.date_iso and e.professional_id is None),
        None,
    )
    staff_exception = next(
        (e for e in ctx.exceptions if e.date == ctx.date_iso and e.professional_id is not None),
        None,
    )

    if salon_exception is not None and salon_exception.is_closed:
        return None
    if staff_exception is not None and staff_exception.is_closed:
        return None

    # An open date exception also reopens a day that is closed or missing in
    # the weekly schedule (e.g. exceptional opening on a usual day off).
    has_open_exception = salon_exception is not None or staff_exception is not None
    if not has_open_exception and (weekly is None or weekly.is_closed):
        return None

    opens_at = _first_not_none(
        staff_exception.opens_at_minutes if staff_exception else None,
        salon_exception.opens_at_minutes if salon_exception else None,
        weekly.opens_at_minutes if weekly is not None else None,
    )
    closes_at = _first_not_none(
        staff_exception.closes_at_minutes if staff_exception else None,
        salon_exception.closes_at_minutes if salon_exception else None,
        weekly.closes_at_minutes if weekly is not None else None,
    )
    if opens_at is None or closes_at is None or opens_at >= closes_at:
        return None
    return opens_at, closes_at


def compute_slots(ctx: SlotContext) -> list[dict]:
    window = effective_window(ctx)
    if window is None:
        return []

    opens_at, closes_at = window
    total = ctx.duration_minutes + (ctx.buffer_minutes or 0)
    earliest = ctx.now + _minutes(ctx.min_lead_time_minutes)
    slots: list[dict] = []

    start = opens_at
    while start + ctx.duration_minutes <= closes_at:
        start_at = instant_at(ctx.date_iso, start, ctx.timezone)
        end_at = start_at + _minutes(ctx.duration_minutes)
        blocked_until = start_at + _minutes(total)

        if start_at < earliest:
            start += ctx.granularity_minutes
            continue
        if any(
            intervals_overlap(start_at, blocked_until, interval.start_at, interval.end_at)
            for interval in ctx.busy
        ):
            start += ctx.granularity_minutes
            continue

        slots.append(
            {
                "startAt": iso(start_at),
                "endAt": iso(end_at),
                "startMinutes": start,
                "label": format_minutes(start),
            }
        )
        start += ctx.granularity_minutes

    return slots


def validate_requested_window(
    ctx: SlotContext, start_at: datetime, end_at: datetime
) -> Optional[str]:
    window = effective_window(ctx)
    if window is None:
        return "CLOSED"

    if start_at < ctx.now + _minutes(ctx.min_lead_time_minutes):
        return "IN_THE_PAST"

    start_minutes = minutes_of_day(start_at, ctx.timezone)
    end_minutes = minutes_of_day(end_at, ctx.timezone)
    # A booking ending exactly at midnight is still the same day (24/7 salons).
    if end_minutes == 0 and start_minutes != 0:
        end_minutes = 24 * 60
    crosses_midnight = start_minutes > end_minutes

    if crosses_midnight:
        return "OUTSIDE_OPENING_HOURS"
    if start_minutes < window[0] or end_minutes > window[1]:
        return "OUTSIDE_OPENING_HOURS"
    # Slots are generated from the opening minute (compute_slots), so the grid
    # is anchored on the window start — not on midnight.
    if (start_minutes - window[0]) % ctx.granularity_minutes != 0:
        return "OFF_GRID"
    if any(
        intervals_overlap(start_at, end_at, interval.start_at, interval.end_at)
        for interval in ctx.busy
    ):
        return "SLOT_TAKEN"
    return None


async def build_availability_context(
    db: AsyncSession,
    salon_id_or_slug: str,
    service_id: str,
    date_iso_str: str,
    professional_id: Optional[str] = None,
) -> AvailabilityContext:
    salon = await db.scalar(
        select(Salon).where(
            *public_salon_conditions(),
            or_(Salon.id == salon_id_or_slug, Salon.slug == salon_id_or_slug),
        )
    )
    if salon is None:
        raise not_found("Salon introuvable.")

    service = await db.scalar(
        select(Service).where(
            Service.id == service_id,
            Service.salonId == salon.id,
            Service.isActive.is_(True),
        )
    )
    if service is None:
        raise not_found("Prestation introuvable pour ce salon.")

    if professional_id:
        professional = await db.scalar(
            select(Professional)
            .outerjoin(User, User.id == Professional.userId)
            .where(
                Professional.id == professional_id,
                Professional.salonId == salon.id,
                Professional.isActive.is_(True),
                or_(Professional.userId.is_(None), User.isActive.is_(True)),
            )
        )
        if professional is None:
            raise not_found("Professionnel introuvable pour ce salon.")
        # Same assignment rule as booking creation: a professional with an
        # explicit service list only offers the services on it.
        assignments = (
            await db.scalars(
                select(ProfessionalService.serviceId).where(
                    ProfessionalService.professionalId == professional.id
                )
            )
        ).all()
        if assignments and service.id not in assignments:
            raise conflict("Ce professionnel ne réalise pas cette prestation.")

    today_iso = local_date_iso(now_utc(), salon.timezone)
    max_iso = add_days(today_iso, settings.MAX_ADVANCE_DAYS)
    if date_iso_str < today_iso:
        raise bad_request("Cette date est déjà passée.")
    if date_iso_str > max_iso:
        raise bad_request(
            f"Les réservations sont ouvertes jusqu’à {settings.MAX_ADVANCE_DAYS} jours à l’avance."
        )

    day_start = instant_at(date_iso_str, 0, salon.timezone)
    day_end = instant_at(date_iso_str, 1440, salon.timezone)

    opening_rows = (
        await db.scalars(select(OpeningHour).where(OpeningHour.salonId == salon.id))
    ).all()
    staff_schedule_rows = []
    if professional_id:
        staff_schedule_rows = list(
            (
                await db.scalars(
                    select(ProfessionalSchedule).where(
                        ProfessionalSchedule.professionalId == professional_id
                    )
                )
            ).all()
        )
    schedule_rows = staff_schedule_rows or opening_rows

    exception_filters = [
        AvailabilityException.salonId == salon.id,
        AvailabilityException.date == date_only(date_iso_str),
    ]
    if professional_id:
        exception_filters.append(
            or_(
                AvailabilityException.professionalId.is_(None),
                AvailabilityException.professionalId == professional_id,
            )
        )
    else:
        exception_filters.append(AvailabilityException.professionalId.is_(None))
    exception_rows = (
        await db.scalars(select(AvailabilityException).where(and_(*exception_filters)))
    ).all()

    booking_filters = [
        Booking.salonId == salon.id,
        Booking.status.in_(BLOCKING_STATUSES),
        Booking.startAt < day_end,
        Booking.startAt >= day_start - _minutes(24 * 60),
    ]
    if professional_id:
        booking_filters.append(Booking.professionalId == professional_id)
    # Without a chosen professional, every booking of the salon blocks the slot:
    # bookings are auto-assigned to a staff member at creation time.
    booking_rows = (
        await db.execute(
            select(Booking.startAt, Booking.endAt).where(and_(*booking_filters))
        )
    ).all()

    return AvailabilityContext(
        salon_id=salon.id,
        salon_name=salon.name,
        salon_slug=salon.slug,
        timezone=salon.timezone,
        service_id=service.id,
        service_name=service.name,
        service_price=money(service.price) or 0.0,
        service_duration=service.durationMinutes,
        date_iso=date_iso_str,
        opening_hours=(
            [
                OpeningWindow(
                    row.dayOfWeek,
                    row.isClosed,
                    row.opensAtMinutes,
                    row.closesAtMinutes,
                )
                for row in schedule_rows
            ]
            if schedule_rows
            else [
                # New salons are bookable 24/7 until they configure their hours.
                OpeningWindow(day, False, 0, 24 * 60)
                for day in range(7)
            ]
        ),
        exceptions=[
            DateException(
                date=row.date.isoformat(),
                professional_id=row.professionalId,
                is_closed=row.isClosed,
                opens_at_minutes=row.opensAtMinutes,
                closes_at_minutes=row.closesAtMinutes,
            )
            for row in exception_rows
        ],
        busy=[BusyInterval(row.startAt, row.endAt) for row in booking_rows],
    )


def context_to_slot_context(context: AvailabilityContext, now: Optional[datetime] = None) -> SlotContext:
    return SlotContext(
        timezone=context.timezone,
        date_iso=context.date_iso,
        day_of_week=day_of_week(context.date_iso),
        opening_hours=context.opening_hours,
        exceptions=context.exceptions,
        duration_minutes=context.service_duration,
        granularity_minutes=settings.SLOT_GRANULARITY_MINUTES,
        busy=context.busy,
        now=now or now_utc(),
        min_lead_time_minutes=settings.MIN_LEAD_TIME_MINUTES,
    )


async def get_availability(
    db: AsyncSession,
    salon_id_or_slug: str,
    service_id: str,
    date_iso_str: str,
    professional_id: Optional[str] = None,
) -> dict:
    context = await build_availability_context(
        db, salon_id_or_slug, service_id, date_iso_str, professional_id
    )
    slots = compute_slots(context_to_slot_context(context))
    return {
        "salon": {
            "id": context.salon_id,
            "name": context.salon_name,
            "slug": context.salon_slug,
            "timezone": context.timezone,
        },
        "service": {
            "id": context.service_id,
            "name": context.service_name,
            "price": context.service_price,
            "durationMinutes": context.service_duration,
        },
        "date": context.date_iso,
        "slots": slots,
        "rules": {
            "granularityMinutes": settings.SLOT_GRANULARITY_MINUTES,
            "minLeadTimeMinutes": settings.MIN_LEAD_TIME_MINUTES,
            "maxAdvanceDays": settings.MAX_ADVANCE_DAYS,
            "timezone": context.timezone,
        },
    }


def _first_not_none(*values):
    for value in values:
        if value is not None:
            return value
    return None


def _minutes(count: int):
    from datetime import timedelta

    return timedelta(minutes=count)
