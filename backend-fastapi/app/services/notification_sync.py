"""Backfill notifications for data that predates the notification system.

The sync is idempotent: it only fills gaps (unread messages, recent reviews and
upcoming bookings) and never duplicates an event already notified.
"""

from __future__ import annotations

from datetime import timedelta
from typing import Optional
from zoneinfo import ZoneInfo

from sqlalchemy import func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..models import (
    Booking,
    BookingStatus,
    Conversation,
    Notification,
    Professional,
    Review,
    Role,
    Salon,
    User,
)
from ..timeutil import now_utc
from . import notifications as notifications_service

BOOKING_TYPES = (
    notifications_service.BOOKING_CREATED,
    notifications_service.BOOKING_CONFIRMED,
    notifications_service.BOOKING_REFUSED,
    notifications_service.BOOKING_MODIFIED,
)


async def sync_user_notifications(db: AsyncSession, user: User) -> int:
    if user.role not in (Role.CLIENT, Role.SALON_OWNER, Role.PROFESSIONAL):
        return 0
    created = 0
    created += await _sync_messages(db, user)
    created += await _sync_reviews(db, user)
    created += await _sync_bookings(db, user)
    return created


async def _sync_messages(db: AsyncSession, user: User) -> int:
    statement = select(Conversation).options(selectinload(Conversation.messages))
    if user.role == Role.CLIENT:
        statement = statement.where(Conversation.clientId == user.id)
    elif user.role == Role.SALON_OWNER:
        owned = select(Salon.id).where(Salon.ownerId == user.id)
        statement = statement.where(Conversation.salonId.in_(owned))
    else:
        professional = await _professional_for(db, user)
        if professional is None:
            return 0
        statement = statement.where(
            Conversation.salonId == professional.salonId,
            or_(
                Conversation.professionalId.is_(None),
                Conversation.professionalId == professional.id,
            ),
        )

    conversations = (await db.scalars(statement)).all()
    created = 0
    for conversation in conversations:
        unread = [
            message
            for message in conversation.messages
            if message.senderId != user.id and message.readAt is None
        ]
        if not unread:
            continue
        latest = max(unread, key=lambda message: message.createdAt)
        latest_notified_at = await db.scalar(
            select(func.max(Notification.createdAt)).where(
                Notification.userId == user.id,
                Notification.type == notifications_service.MESSAGE,
                Notification.referenceId == conversation.id,
            )
        )
        if (
            latest_notified_at is not None
            and latest_notified_at >= latest.createdAt
        ):
            # This message has already been notified (read or not); do not
            # recreate a duplicate when only the notification was marked read.
            continue
        sender_name = (
            await db.scalar(select(User.fullName).where(User.id == latest.senderId))
            or "Lamsa"
        )
        preview = latest.body.strip()
        if len(preview) > 120:
            preview = preview[:117] + "…"
        row = await notifications_service.add(
            db,
            user.id,
            type=notifications_service.MESSAGE,
            title=f"Nouveau message de {sender_name}",
            body=preview,
            reference_id=conversation.id,
            data={
                "conversationId": conversation.id,
                "senderId": latest.senderId,
                "senderName": sender_name,
            },
        )
        row.createdAt = latest.createdAt
        created += 1
    return created


async def _professional_for(
    db: AsyncSession, user: User
) -> Optional[Professional]:
    return await db.scalar(
        select(Professional).where(Professional.userId == user.id)
    )


async def _sync_reviews(db: AsyncSession, user: User) -> int:
    cutoff = now_utc() - timedelta(days=30)
    professional = (
        await _professional_for(db, user)
        if user.role == Role.PROFESSIONAL
        else None
    )
    owned = (
        select(Salon.id).where(Salon.ownerId == user.id)
        if user.role == Role.SALON_OWNER
        else None
    )

    if user.role == Role.SALON_OWNER:
        scope = Review.salonId.in_(owned)
        if professional is not None:
            scope = or_(scope, Review.professionalId == professional.id)
    elif user.role == Role.PROFESSIONAL:
        if professional is None:
            return 0
        scope = Review.professionalId == professional.id
    else:
        return 0

    rows = (
        await db.execute(
            select(Review, User)
            .join(User, User.id == Review.clientId)
            .options(
                selectinload(Review.salon),
                selectinload(Review.professional),
            )
            .where(
                Review.isPublished.is_(True),
                Review.createdAt >= cutoff,
                Review.clientId != user.id,
                scope,
            )
            .order_by(Review.createdAt.desc())
            .limit(20)
        )
    ).all()

    created = 0
    for review, client in rows:
        existing = await db.scalar(
            select(Notification.id)
            .where(
                Notification.userId == user.id,
                Notification.type == notifications_service.REVIEW,
                Notification.referenceId == review.id,
            )
            .limit(1)
        )
        if existing is not None:
            continue
        is_own_review = (
            professional is not None and review.professionalId == professional.id
        )
        if is_own_review:
            title = "Nouvel avis sur votre prestation"
            body = f"{client.fullName} vous a attribué {review.rating}★."
        else:
            target = (
                review.professional.displayName
                if review.professional is not None
                else (review.salon.name if review.salon is not None else "le salon")
            )
            title = "Nouvel avis client"
            body = f"{client.fullName} a laissé {review.rating}★ à {target}."
        row = await notifications_service.add(
            db,
            user.id,
            type=notifications_service.REVIEW,
            title=title,
            body=body,
            reference_id=review.id,
            data={
                "reviewId": review.id,
                "salonId": review.salonId,
                "professionalId": review.professionalId,
                "rating": review.rating,
            },
        )
        row.createdAt = review.createdAt
        created += 1
    return created


def _when(booking: Booking) -> str:
    timezone_name = booking.salon.timezone or "Africa/Casablanca"
    local = booking.startAt.astimezone(ZoneInfo(timezone_name))
    return local.strftime("%d/%m/%Y à %H:%M")


async def _sync_bookings(db: AsyncSession, user: User) -> int:
    now = now_utc()
    filters = [
        Booking.startAt >= now,
        Booking.status.in_((BookingStatus.PENDING, BookingStatus.CONFIRMED)),
    ]
    if user.role == Role.CLIENT:
        filters.append(Booking.clientId == user.id)
    elif user.role == Role.SALON_OWNER:
        filters.append(
            Booking.salonId.in_(select(Salon.id).where(Salon.ownerId == user.id))
        )
    elif user.role == Role.PROFESSIONAL:
        professional = await _professional_for(db, user)
        if professional is None:
            return 0
        filters.append(Booking.professionalId == professional.id)
    else:
        return 0

    bookings = (
        await db.scalars(
            select(Booking)
            .options(
                selectinload(Booking.salon),
                selectinload(Booking.service),
                selectinload(Booking.professional),
                selectinload(Booking.client),
            )
            .where(*filters)
            .order_by(Booking.startAt.asc())
            .limit(20)
        )
    ).all()

    created = 0
    for booking in bookings:
        existing = await db.scalar(
            select(Notification.id)
            .where(
                Notification.userId == user.id,
                Notification.referenceId == booking.id,
                Notification.type.in_(BOOKING_TYPES),
            )
            .limit(1)
        )
        if existing is not None:
            continue

        when = _when(booking)
        if booking.status == BookingStatus.PENDING:
            type = notifications_service.BOOKING_CREATED
            if booking.clientId == user.id:
                title = "Réservation en attente"
                body = (
                    f"Votre demande pour {booking.service.name} chez "
                    f"{booking.salon.name} le {when} attend confirmation."
                )
            else:
                title = "Nouvelle réservation"
                body = (
                    f"{booking.client.fullName} a réservé "
                    f"{booking.service.name} le {when}."
                )
        else:
            type = notifications_service.BOOKING_CONFIRMED
            title = "Réservation confirmée"
            if booking.clientId == user.id:
                body = (
                    f"{booking.salon.name} a confirmé votre rendez-vous "
                    f"{booking.service.name} le {when}."
                )
            else:
                body = (
                    f"Le rendez-vous de {booking.client.fullName} "
                    f"({booking.service.name}) le {when} est confirmé."
                )

        row = await notifications_service.add(
            db,
            user.id,
            type=type,
            title=title,
            body=body,
            reference_id=booking.id,
            data={
                "bookingId": booking.id,
                "salonId": booking.salonId,
                "professionalId": booking.professionalId,
                "status": booking.status.value,
            },
        )
        row.createdAt = booking.updatedAt or booking.createdAt
        created += 1
    return created
