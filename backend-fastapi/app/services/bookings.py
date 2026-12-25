from __future__ import annotations

from datetime import datetime, timezone
from typing import Optional

from sqlalchemy import func, or_, select, text
from sqlalchemy.exc import DBAPIError, IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..config import settings
from ..db import SessionLocal
from ..errors import (
    AppError,
    bad_request,
    conflict,
    forbidden,
    invalid_transition,
    not_found,
    slot_unavailable,
)
from ..ids import cuid
from ..models import (
    Booking,
    BookingStatus,
    Professional,
    ProfessionalService,
    Role,
    Salon,
    SalonStatus,
    Service,
    User,
)
from . import promotions as promotions_service
from . import subscriptions as subscriptions_service
from ..services.availability import (
    BLOCKING_STATUSES,
    build_availability_context,
    context_to_slot_context,
    validate_requested_window,
)
from ..timeutil import (
    add_days,
    instant_at,
    local_date_iso,
    now_utc,
)
from ..utils import iso, money, page_meta, pagination_from
from . import booking_notifications, notifications as notifications_service
from .visibility import salon_is_public

TRANSITIONS = {
    BookingStatus.PENDING: [
        BookingStatus.CONFIRMED,
        BookingStatus.REJECTED,
        BookingStatus.CANCELLED,
    ],
    BookingStatus.CONFIRMED: [
        BookingStatus.COMPLETED,
        BookingStatus.NO_SHOW,
        BookingStatus.CANCELLED,
    ],
    BookingStatus.COMPLETED: [],
    BookingStatus.CANCELLED: [],
    BookingStatus.REJECTED: [],
    BookingStatus.NO_SHOW: [],
}

ACTOR_RULES = {
    BookingStatus.CONFIRMED: [Role.SALON_OWNER, Role.ADMIN],
    BookingStatus.REJECTED: [Role.SALON_OWNER, Role.ADMIN],
    BookingStatus.COMPLETED: [Role.SALON_OWNER, Role.ADMIN],
    BookingStatus.NO_SHOW: [Role.SALON_OWNER, Role.ADMIN],
    BookingStatus.CANCELLED: [Role.CLIENT, Role.SALON_OWNER, Role.ADMIN],
    BookingStatus.PENDING: [],
}


def assert_transition(from_status: BookingStatus, to_status: BookingStatus, actor: Role) -> None:
    if to_status not in TRANSITIONS[from_status]:
        raise invalid_transition(f"Transition {from_status.value} → {to_status.value} impossible.")
    if actor not in ACTOR_RULES[to_status]:
        raise invalid_transition(
            f"Un compte {actor.value} ne peut pas passer une réservation à {to_status.value}."
        )


def allowed_transitions(from_status: BookingStatus, actor: Role) -> list[BookingStatus]:
    return [status for status in TRANSITIONS[from_status] if actor in ACTOR_RULES[status]]


def booking_dto(booking: Booking) -> dict:
    return {
        "id": booking.id,
        "clientId": booking.clientId,
        "professionalId": booking.professionalId,
        "status": booking.status.value,
        "startAt": iso(booking.startAt),
        "endAt": iso(booking.endAt),
        "totalPrice": money(booking.totalPrice) or 0,
        "originalPrice": money(booking.originalPrice),
        "discountAmount": money(booking.discountAmount) or 0,
        "promotionId": booking.promotionId,
        "currency": booking.currency,
        "notes": booking.notes,
        "cancelledAt": iso(booking.cancelledAt),
        "createdAt": iso(booking.createdAt),
        "updatedAt": iso(booking.updatedAt),
        "salon": {
            "id": booking.salon.id,
            "name": booking.salon.name,
            "slug": booking.salon.slug,
            "coverImage": booking.salon.coverImage,
            "phone": booking.salon.phone,
            "timezone": booking.salon.timezone,
            "city": {"id": booking.salon.city.id, "name": booking.salon.city.name},
        },
        "service": {
            "id": booking.service.id,
            "name": booking.service.name,
            "durationMinutes": booking.service.durationMinutes,
        },
        "professional": (
            {
                "id": booking.professional.id,
                "displayName": booking.professional.displayName,
            }
            if booking.professional is not None
            else None
        ),
        "client": {
            "id": booking.client.id,
            "fullName": booking.client.fullName,
            "phone": booking.client.phone,
        },
    }


async def _load_booking(db: AsyncSession, booking_id: str) -> Booking:
    booking = await db.scalar(
        select(Booking)
        .options(
            selectinload(Booking.salon).selectinload(Salon.city),
            selectinload(Booking.service),
            selectinload(Booking.professional),
            selectinload(Booking.client),
        )
        .where(Booking.id == booking_id)
    )
    if booking is None:
        raise not_found("Réservation introuvable.")
    return booking


def _sqlstate(error: Exception) -> Optional[str]:
    original = getattr(error, "orig", None)
    state = getattr(original, "sqlstate", None)
    if state is None:
        state = getattr(getattr(original, "__cause__", None), "sqlstate", None)
    return state


def _reason_to_error(reason: str) -> Exception:
    if reason == "IN_THE_PAST":
        return bad_request("Ce créneau est déjà passé.")
    if reason == "CLOSED":
        return conflict("Le salon est fermé à cette date.")
    if reason == "OUTSIDE_OPENING_HOURS":
        return conflict("Ce créneau est en dehors des horaires d’ouverture.")
    if reason == "OFF_GRID":
        return bad_request(
            f"Les créneaux sont proposés toutes les {settings.SLOT_GRANULARITY_MINUTES} minutes."
        )
    if reason == "SLOT_TAKEN":
        return slot_unavailable()
    return conflict("Créneau indisponible.")


async def _create_once(
    client_id: str,
    salon_id: str,
    service_id: str,
    professional_id: Optional[str],
    start_at: datetime,
    notes: Optional[str],
) -> str:
    """Runs the whole creation in a SERIALIZABLE transaction; returns booking id."""
    async with SessionLocal() as db:
        await db.execute(text("SET TRANSACTION ISOLATION LEVEL SERIALIZABLE"))

        row = (
            await db.execute(
                select(Service, Salon)
                .join(Salon, Salon.id == Service.salonId)
                .where(
                    Service.id == service_id,
                    Service.salonId == salon_id,
                    Service.isActive.is_(True),
                )
            )
        ).first()
        if row is None:
            raise not_found("Prestation introuvable pour ce salon.")
        service, salon = row
        if salon.status != SalonStatus.APPROVED or not await salon_is_public(
            db, salon.id
        ):
            raise not_found("Prestation introuvable pour ce salon.")

        end_at = start_at + _minutes(service.durationMinutes)
        date_iso = local_date_iso(start_at, salon.timezone)

        if professional_id:
            await _assert_assignable_professional(
                db, salon.id, service.id, professional_id
            )
            await _lock_resource(db, professional_id)
            reason = await _slot_rejection(
                db, salon.id, service.id, date_iso, start_at, end_at, professional_id
            )
            if reason is not None:
                raise _reason_to_error(reason)
        else:
            # "No preference": pick the first active professional able to do
            # the service whose own schedule, exceptions and bookings allow the
            # slot, so the booking always reaches a professional account.
            candidates = await _eligible_professional_ids(db, salon.id, service.id)
            if candidates:
                chosen: Optional[str] = None
                reasons: list[str] = []
                for candidate_id in candidates:
                    await _lock_resource(db, candidate_id)
                    reason = await _slot_rejection(
                        db, salon.id, service.id, date_iso, start_at, end_at, candidate_id
                    )
                    if reason is None:
                        chosen = candidate_id
                        break
                    reasons.append(reason)
                if chosen is None:
                    raise _reason_to_error(_combine_reasons(reasons))
                professional_id = chosen
            elif await _has_active_professional(db, salon.id):
                # The salon has staff, but none of them performs this service.
                raise conflict(
                    "Aucun professionnel n’est disponible pour cette prestation."
                )
            else:
                # Salon without any staff account: validate salon-wide hours.
                await _lock_resource(db, salon.id)
                reason = await _slot_rejection(
                    db, salon.id, service.id, date_iso, start_at, end_at, None
                )
                if reason is not None:
                    raise _reason_to_error(reason)

        final_price, discount, promotion = await promotions_service.best_discount(
            db, salon.id, service.id, service.price, start_at
        )
        booking = Booking(
            id=cuid(),
            clientId=client_id,
            salonId=salon.id,
            serviceId=service.id,
            professionalId=professional_id,
            startAt=start_at,
            endAt=end_at,
            status=BookingStatus.PENDING,
            totalPrice=final_price,
            originalPrice=service.price if promotion is not None else None,
            discountAmount=discount,
            promotionId=promotion.id if promotion is not None else None,
            notes=notes,
        )
        db.add(booking)
        await db.commit()
        return booking.id


async def _lock_resource(db: AsyncSession, resource_id: str) -> None:
    await db.execute(
        text("SELECT pg_advisory_xact_lock(hashtext(:key))"),
        {"key": f"booking:{resource_id}"},
    )


async def _assert_assignable_professional(
    db: AsyncSession, salon_id: str, service_id: str, professional_id: str
) -> None:
    professional = await db.scalar(
        select(Professional)
        .outerjoin(User, User.id == Professional.userId)
        .where(
            Professional.id == professional_id,
            Professional.salonId == salon_id,
            Professional.isActive.is_(True),
            or_(Professional.userId.is_(None), User.isActive.is_(True)),
        )
    )
    if professional is None:
        raise not_found("Professionnel introuvable pour ce salon.")
    assignments = (
        await db.scalars(
            select(ProfessionalService.serviceId).where(
                ProfessionalService.professionalId == professional.id
            )
        )
    ).all()
    if assignments and service_id not in assignments:
        raise conflict("Ce professionnel ne réalise pas cette prestation.")


async def _has_active_professional(db: AsyncSession, salon_id: str) -> bool:
    found = await db.scalar(
        select(Professional.id)
        .outerjoin(User, User.id == Professional.userId)
        .where(
            Professional.salonId == salon_id,
            Professional.isActive.is_(True),
            or_(Professional.userId.is_(None), User.isActive.is_(True)),
        )
        .limit(1)
    )
    return found is not None


async def _eligible_professional_ids(
    db: AsyncSession, salon_id: str, service_id: str
) -> list[str]:
    """Active staff able to perform the service, in display-name order."""
    candidates = (
        await db.scalars(
            select(Professional.id)
            .outerjoin(User, User.id == Professional.userId)
            .where(
                Professional.salonId == salon_id,
                Professional.isActive.is_(True),
                or_(Professional.userId.is_(None), User.isActive.is_(True)),
            )
            .order_by(Professional.displayName.asc())
        )
    ).all()
    if not candidates:
        return []
    assignments: dict[str, set[str]] = {}
    rows = await db.execute(
        select(
            ProfessionalService.professionalId,
            ProfessionalService.serviceId,
        ).where(ProfessionalService.professionalId.in_(candidates))
    )
    for professional_id, assigned_service_id in rows.all():
        assignments.setdefault(professional_id, set()).add(assigned_service_id)
    return [
        professional_id
        for professional_id in candidates
        if not assignments.get(professional_id)
        or service_id in assignments[professional_id]
    ]


async def _slot_rejection(
    db: AsyncSession,
    salon_id: str,
    service_id: str,
    date_iso: str,
    start_at: datetime,
    end_at: datetime,
    professional_id: Optional[str],
) -> Optional[str]:
    context = await build_availability_context(
        db, salon_id, service_id, date_iso, professional_id
    )
    slot_context = context_to_slot_context(context, now=now_utc())
    return validate_requested_window(slot_context, start_at, end_at)


def _combine_reasons(reasons: list[str]) -> str:
    """Pick the most useful rejection when no professional can take the slot."""
    priority = [
        "OFF_GRID",
        "IN_THE_PAST",
        "SLOT_TAKEN",
        "OUTSIDE_OPENING_HOURS",
        "CLOSED",
    ]
    for reason in priority:
        if reason in reasons:
            return reason
    return "SLOT_TAKEN"


async def create_booking(
    db: AsyncSession,
    client_id: str,
    client_role: Role,
    salon_id: str,
    service_id: str,
    professional_id: Optional[str],
    start_at: datetime,
    notes: Optional[str],
) -> dict:
    # Only clients book. Salon owners, professionals and admins receive
    # bookings; they never place them. Kept here as a second barrier behind
    # the router's require_roles(CLIENT).
    if client_role != Role.CLIENT:
        raise forbidden("Seuls les clients peuvent réserver.")

    if start_at.tzinfo is None:
        raise bad_request("Date de début invalide.")
    start_at = start_at.astimezone(timezone.utc)

    salon = await db.scalar(
        select(Salon)
        .options(selectinload(Salon.owner))
        .where(Salon.id == salon_id)
    )
    if salon is not None and salon.owner is not None:
        if not await subscriptions_service.owner_is_accepting_bookings(
            db, salon.owner
        ):
            raise AppError(
                403,
                "SUBSCRIPTION_INACTIVE",
                "Ce salon n’accepte pas de nouvelles réservations pour le moment.",
            )

    last_error: Optional[Exception] = None
    for attempt in range(2):
        try:
            booking_id = await _create_once(
                client_id, salon_id, service_id, professional_id, start_at, notes
            )
            booking = await _load_booking(db, booking_id)
            rows = await booking_notifications.on_created(db, booking)
            await db.commit()
            await notifications_service.broadcast(db, rows)
            return booking_dto(booking)
        except IntegrityError as error:
            if _sqlstate(error) == "23P01":
                raise slot_unavailable() from error
            last_error = error
            if attempt == 0:
                continue
            raise
        except DBAPIError as error:
            if _sqlstate(error) in ("40001", "40P01") and attempt == 0:
                last_error = error
                continue
            raise
        except Exception:
            raise

    raise last_error  # pragma: no cover


async def list_my_bookings(
    db: AsyncSession,
    client_id: str,
    scope: str,
    status: Optional[str],
    page: int,
    limit: int,
) -> dict:
    page, limit, skip = pagination_from(page, limit)
    now = now_utc()

    filters = [Booking.clientId == client_id]
    status_enum = BookingStatus(status) if status else None
    if status_enum is not None:
        filters.append(Booking.status == status_enum)
    if scope == "upcoming":
        filters.append(Booking.startAt >= now)
        if status_enum is None:
            filters.append(Booking.status.in_(BLOCKING_STATUSES))
    elif scope == "past":
        filters.append(Booking.startAt < now)

    total = await db.scalar(select(func.count()).select_from(Booking).where(*filters)) or 0
    rows = (
        await db.scalars(
            select(Booking)
            .options(
                selectinload(Booking.salon).selectinload(Salon.city),
                selectinload(Booking.service),
                selectinload(Booking.professional),
                selectinload(Booking.client),
            )
            .where(*filters)
            .order_by(
                Booking.startAt.desc() if scope == "past" else Booking.startAt.asc()
            )
            .offset(skip)
            .limit(limit)
        )
    ).all()

    return {
        "items": [booking_dto(row) for row in rows],
        "meta": page_meta(page, limit, int(total)),
    }


async def get_booking_for_user(db: AsyncSession, booking_id: str, user: User) -> dict:
    booking = await _load_booking(db, booking_id)
    is_client = booking.clientId == user.id
    is_owner = booking.salon.ownerId == user.id
    is_admin = user.role == Role.ADMIN
    is_assigned_pro = False
    if booking.professionalId is not None:
        is_assigned_pro = (
            await db.scalar(
                select(func.count())
                .select_from(Professional)
                .where(
                    Professional.id == booking.professionalId,
                    Professional.userId == user.id,
                )
            )
            or 0
        ) > 0

    if not (is_client or is_owner or is_admin or is_assigned_pro):
        raise not_found("Réservation introuvable.")

    actor = Role.CLIENT if is_client else Role.SALON_OWNER
    return {
        **booking_dto(booking),
        "permissions": {
            "canCancel": (is_client or is_owner or is_admin)
            and BookingStatus.CANCELLED in allowed_transitions(booking.status, actor),
            "canManage": is_owner or is_admin,
            "isReviewable": is_client and booking.status == BookingStatus.COMPLETED,
        },
    }


async def cancel_booking(db: AsyncSession, booking_id: str, user: User) -> dict:
    booking = await _load_booking(db, booking_id)
    is_client = booking.clientId == user.id
    is_owner = booking.salon.ownerId == user.id
    is_admin = user.role == Role.ADMIN
    if not (is_client or is_owner or is_admin):
        raise not_found("Réservation introuvable.")

    actor = Role.ADMIN if is_admin else (Role.SALON_OWNER if is_owner else Role.CLIENT)
    assert_transition(booking.status, BookingStatus.CANCELLED, actor)

    booking.status = BookingStatus.CANCELLED
    booking.cancelledAt = now_utc()
    booking.cancelledById = user.id
    rows = await booking_notifications.on_status_change(
        db, booking, actor_id=user.id
    )
    await db.commit()
    await notifications_service.broadcast(db, rows)
    return booking_dto(await _load_booking(db, booking.id))


async def list_owner_bookings(
    db: AsyncSession, user: User, query
) -> dict:  # noqa: ANN001
    page, limit, skip = pagination_from(query.page, query.limit)

    # Admins moderate every salon (the owner router admits ADMIN).
    salon_filters = (
        [] if user.role == Role.ADMIN else [Salon.ownerId == user.id]
    )
    if query.salonId:
        salon_filters.append(Salon.id == query.salonId)
    salons = (
        await db.execute(select(Salon.id, Salon.timezone).where(*salon_filters))
    ).all()
    if not salons:
        return {"items": [], "meta": page_meta(page, limit, 0)}

    salon_ids = [row[0] for row in salons]
    filters = [Booking.salonId.in_(salon_ids)]
    if query.status:
        filters.append(Booking.status == BookingStatus(query.status))
    if query.from_ or query.to:
        timezone_name = salons[0][1]
        if query.from_:
            filters.append(Booking.startAt >= instant_at(query.from_, 0, timezone_name))
        if query.to:
            filters.append(
                Booking.startAt < instant_at(add_days(query.to, 1), 0, timezone_name)
            )

    total = await db.scalar(select(func.count()).select_from(Booking).where(*filters)) or 0
    rows = (
        await db.scalars(
            select(Booking)
            .options(
                selectinload(Booking.salon).selectinload(Salon.city),
                selectinload(Booking.service),
                selectinload(Booking.professional),
                selectinload(Booking.client),
            )
            .where(*filters)
            .order_by(Booking.startAt.asc())
            .offset(skip)
            .limit(limit)
        )
    ).all()
    return {
        "items": [booking_dto(row) for row in rows],
        "meta": page_meta(page, limit, int(total)),
    }


async def update_booking_status_as_owner(
    db: AsyncSession, user: User, booking_id: str, next_status: str
) -> dict:
    booking = await _load_booking(db, booking_id)
    is_admin = user.role == Role.ADMIN
    if not is_admin and booking.salon.ownerId != user.id:
        raise not_found("Réservation introuvable.")

    target = BookingStatus(next_status)
    actor = Role.ADMIN if is_admin else Role.SALON_OWNER
    assert_transition(booking.status, target, actor)

    booking.status = target
    if target == BookingStatus.CANCELLED:
        booking.cancelledAt = now_utc()
        booking.cancelledById = user.id
    rows = await booking_notifications.on_status_change(
        db, booking, actor_id=user.id
    )
    await db.commit()
    await notifications_service.broadcast(db, rows)
    return booking_dto(await _load_booking(db, booking_id))


async def list_professional_bookings(
    db: AsyncSession, user_id: str, status: Optional[str], page: int, limit: int
) -> dict:
    professional_id = await db.scalar(
        select(Professional.id).where(Professional.userId == user_id)
    )
    if professional_id is None:
        raise not_found("Aucun profil professionnel n’est lié à ce compte.")

    page, limit, skip = pagination_from(page, limit)
    filters = [Booking.professionalId == professional_id]
    filters.append(
        Booking.status == BookingStatus(status)
        if status
        else Booking.status.in_(BLOCKING_STATUSES)
    )

    total = await db.scalar(select(func.count()).select_from(Booking).where(*filters)) or 0
    rows = (
        await db.scalars(
            select(Booking)
            .options(
                selectinload(Booking.salon).selectinload(Salon.city),
                selectinload(Booking.service),
                selectinload(Booking.professional),
                selectinload(Booking.client),
            )
            .where(*filters)
            .order_by(Booking.startAt.asc())
            .offset(skip)
            .limit(limit)
        )
    ).all()
    return {
        "items": [booking_dto(row) for row in rows],
        "meta": page_meta(page, limit, int(total)),
    }


def _minutes(count: int):
    from datetime import timedelta

    return timedelta(minutes=count)
