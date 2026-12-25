"""Real owner analytics: bookings, revenue, clients, services, employees."""

from __future__ import annotations

from datetime import date, datetime, time, timedelta, timezone
from decimal import Decimal
from typing import Optional

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..config import settings
from ..errors import bad_request
from ..models import Booking, BookingStatus, Professional, Review, Salon, Service, User
from ..services.salons import assert_salon_access
from ..timeutil import instant_at, local_date_iso, now_utc, parse_iso_date
from . import subscriptions as subscriptions_service

COMPLETED = BookingStatus.COMPLETED
CANCELLED = {
    BookingStatus.CANCELLED,
    BookingStatus.REJECTED,
    BookingStatus.NO_SHOW,
}


def _start_of(day: date, timezone_name: Optional[str] = None) -> datetime:
    tz = timezone_name or settings.DEFAULT_TIMEZONE
    return instant_at(day.isoformat(), 0, tz)


def parse_period(
    from_iso: Optional[str],
    to_iso: Optional[str],
    timezone_name: Optional[str] = None,
) -> tuple[datetime, datetime]:
    tz = timezone_name or settings.DEFAULT_TIMEZONE
    today = date.fromisoformat(local_date_iso(now_utc(), tz))
    if from_iso:
        start_day = parse_iso_date(from_iso)
    else:
        start_day = today - timedelta(days=29)
    if to_iso:
        end_day = parse_iso_date(to_iso)
    else:
        end_day = today
    if end_day < start_day:
        raise bad_request("La date de fin doit être après la date de début.")
    return _start_of(start_day, tz), _start_of(end_day + timedelta(days=1), tz)


def _month_start(value: date) -> date:
    return value.replace(day=1)


def _next_month(value: date) -> date:
    if value.month == 12:
        return date(value.year + 1, 1, 1)
    return date(value.year, value.month + 1, 1)


async def _summary(
    db: AsyncSession,
    salon_id: str,
    start: datetime,
    end: datetime,
    timezone_name: Optional[str] = None,
) -> dict:
    tz = timezone_name or settings.DEFAULT_TIMEZONE
    bookings = list(
        (
            await db.scalars(
                select(Booking)
                .options(
                    selectinload(Booking.service),
                    selectinload(Booking.professional),
                )
                .where(
                    Booking.salonId == salon_id,
                    Booking.startAt >= start,
                    Booking.startAt < end,
                )
            )
        ).all()
    )
    # First real (non-cancelled) booking per client: cancelled/refused/no-show
    # bookings must not create "clients" or make a first visit "returning".
    first_rows = (
        await db.execute(
            select(Booking.clientId, func.min(Booking.startAt))
            .where(
                Booking.salonId == salon_id,
                Booking.status.notin_(list(CANCELLED)),
            )
            .group_by(Booking.clientId)
        )
    ).all()
    first_booking = {client_id: moment for client_id, moment in first_rows}

    status_counts: dict[str, int] = {}
    service_counts: dict[str, dict] = {}
    employee_counts: dict[str, dict] = {}
    daily: dict[str, dict] = {}
    clients: set[str] = set()
    revenue = Decimal("0")
    completed = 0
    cancelled = 0
    for booking in bookings:
        if booking.status not in CANCELLED:
            clients.add(booking.clientId)
        status = booking.status.value
        status_counts[status] = status_counts.get(status, 0) + 1
        day_key = local_date_iso(booking.startAt, tz)
        bucket = daily.setdefault(day_key, {"date": day_key, "bookings": 0, "revenue": 0.0})
        bucket["bookings"] += 1
        if booking.status == COMPLETED:
            completed += 1
            revenue += booking.totalPrice
            bucket["revenue"] = round(bucket["revenue"] + float(booking.totalPrice), 2)
        if booking.status in CANCELLED:
            cancelled += 1
        if booking.service is not None:
            entry = service_counts.setdefault(
                booking.serviceId,
                {
                    "id": booking.serviceId,
                    "name": booking.service.name,
                    "bookings": 0,
                    "revenue": 0.0,
                },
            )
            entry["bookings"] += 1
            if booking.status == COMPLETED:
                entry["revenue"] = round(entry["revenue"] + float(booking.totalPrice), 2)
        if booking.professional is not None:
            entry = employee_counts.setdefault(
                booking.professionalId,
                {
                    "id": booking.professionalId,
                    "name": booking.professional.displayName,
                    "bookings": 0,
                    "revenue": 0.0,
                    "rating": 0.0,
                    "reviewCount": 0,
                },
            )
            entry["bookings"] += 1
            if booking.status == COMPLETED:
                entry["revenue"] = round(entry["revenue"] + float(booking.totalPrice), 2)

    new_clients = sum(
        1 for client_id in clients if first_booking.get(client_id, start) >= start
    )
    returning_clients = len(clients) - new_clients

    rating_rows = (
        await db.execute(
            select(func.avg(Review.rating), func.count())
            .where(
                Review.salonId == salon_id,
                Review.isPublished.is_(True),
                Review.createdAt >= start,
                Review.createdAt < end,
            )
        )
    ).one()
    rating_avg = float(rating_rows[0]) if rating_rows[0] is not None else 0.0
    rating_count = int(rating_rows[1] or 0)

    # Ratings per employee for the period.
    employee_rating_rows = (
        await db.execute(
            select(Review.professionalId, func.avg(Review.rating), func.count())
            .where(
                Review.salonId == salon_id,
                Review.isPublished.is_(True),
                Review.professionalId.is_not(None),
                Review.createdAt >= start,
                Review.createdAt < end,
            )
            .group_by(Review.professionalId)
        )
    ).all()
    employee_ratings = {
        row[0]: (float(row[1]), int(row[2])) for row in employee_rating_rows
    }
    for entry in employee_counts.values():
        rating, count = employee_ratings.get(entry["id"], (0.0, 0))
        entry["rating"] = round(rating, 2)
        entry["reviewCount"] = count

    summary = {
        "totalBookings": len(bookings),
        "completedBookings": completed,
        "cancelledBookings": cancelled,
        "revenue": round(float(revenue), 2),
        "averageTicket": round(float(revenue) / completed, 2) if completed else 0.0,
        "newClients": new_clients,
        "returningClients": returning_clients,
        "uniqueClients": len(clients),
        "rating": round(rating_avg, 2),
        "reviewCount": rating_count,
    }
    return {
        "summary": summary,
        "statusBreakdown": status_counts,
        "topServices": sorted(
            service_counts.values(), key=lambda item: (-item["bookings"], -item["revenue"])
        )[:8],
        "employees": sorted(
            employee_counts.values(),
            key=lambda item: (-item["revenue"], -item["bookings"]),
        ),
        "daily": sorted(daily.values(), key=lambda item: item["date"]),
        "period": {
            "from": local_date_iso(start, tz),
            "to": local_date_iso(end - timedelta(seconds=1), tz),
        },
    }


async def owner_stats(
    db: AsyncSession,
    user: User,
    salon_id: str,
    from_iso: Optional[str],
    to_iso: Optional[str],
) -> dict:
    salon = await assert_salon_access(db, salon_id, user)
    start, end = parse_period(from_iso, to_iso, salon.timezone)
    payload = await _summary(db, salon.id, start, end, salon.timezone)
    include_employees = await subscriptions_service.has_feature(
        db, user, "employee_stats"
    )
    if not include_employees:
        payload["employees"] = []
    payload["salon"] = {"id": salon.id, "name": salon.name}
    payload["premium"] = await subscriptions_service.has_feature(
        db, user, "premium_visibility"
    )
    return payload


async def monthly_reports(
    db: AsyncSession, user: User, salon_id: str, months: int = 6
) -> dict:
    salon = await assert_salon_access(db, salon_id, user)
    months = max(1, min(months, 12))
    today = date.fromisoformat(local_date_iso(now_utc(), salon.timezone))
    current = _month_start(today)
    starts = []
    cursor = current
    for _ in range(months):
        starts.append(cursor)
        cursor = _month_start(cursor - timedelta(days=1))
    starts.reverse()

    rows = []
    for month_start in starts:
        month_end = _next_month(month_start)
        end_dt = _start_of(month_end, salon.timezone)
        start_dt = _start_of(month_start, salon.timezone)
        if end_dt > now_utc():
            end_dt = now_utc()
        if start_dt >= end_dt:
            continue
        summary = (
            await _summary(db, salon.id, start_dt, end_dt, salon.timezone)
        )["summary"]
        rows.append(
            {
                "month": month_start.strftime("%Y-%m"),
                "label": month_start.strftime("%m/%Y"),
                **summary,
            }
        )
    return {
        "salon": {"id": salon.id, "name": salon.name},
        "months": rows,
    }


async def business_reports(
    db: AsyncSession, user: User, salon_id: str, from_iso: Optional[str], to_iso: Optional[str]
) -> dict:
    salon = await assert_salon_access(db, salon_id, user)
    start, end = parse_period(from_iso, to_iso, salon.timezone)
    salon_ids = list(
        (
            await db.scalars(
                select(Salon.id).where(Salon.ownerId == user.id).order_by(Salon.createdAt.asc())
            )
        ).all()
    )
    if salon.id not in salon_ids:
        salon_ids.append(salon.id)
    branches = []
    totals = {
        "revenue": 0.0,
        "bookings": 0,
        "completed": 0,
        "newClients": 0,
        "employees": 0,
    }
    for branch_id in salon_ids:
        branch = await db.get(Salon, branch_id)
        if branch is None:
            continue
        data = await _summary(db, branch_id, start, end, branch.timezone)
        summary = data["summary"]
        totals["revenue"] = round(totals["revenue"] + summary["revenue"], 2)
        totals["bookings"] += summary["totalBookings"]
        totals["completed"] += summary["completedBookings"]
        totals["newClients"] += summary["newClients"]
        totals["employees"] += len(data["employees"])
        branches.append(
            {
                "salon": {"id": branch.id, "name": branch.name, "city": None},
                "summary": summary,
                "topServices": data["topServices"][:5],
                "employees": data["employees"],
            }
        )
    return {
        "period": {
            "from": local_date_iso(start, salon.timezone),
            "to": local_date_iso(end - timedelta(seconds=1), salon.timezone),
        },
        "totals": totals,
        "branches": branches,
    }
