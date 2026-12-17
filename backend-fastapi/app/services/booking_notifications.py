"""Notification text and recipients for booking lifecycle events."""

from __future__ import annotations

from typing import Optional
from zoneinfo import ZoneInfo

from sqlalchemy.ext.asyncio import AsyncSession

from ..models import Booking, BookingStatus
from . import notifications as notifications_service

STATUS_LABELS = {
    BookingStatus.PENDING: "en attente",
    BookingStatus.CONFIRMED: "confirmée",
    BookingStatus.COMPLETED: "terminée",
    BookingStatus.CANCELLED: "annulée",
    BookingStatus.REJECTED: "refusée",
    BookingStatus.NO_SHOW: "non honorée",
}


def _when(booking: Booking) -> str:
    timezone_name = booking.salon.timezone or "Africa/Casablanca"
    local = booking.startAt.astimezone(ZoneInfo(timezone_name))
    return local.strftime("%d/%m/%Y à %H:%M")


def _salon_side_ids(booking: Booking) -> set[str]:
    ids = {booking.salon.ownerId}
    if booking.professional is not None and booking.professional.userId:
        ids.add(booking.professional.userId)
    return ids


def _data(booking: Booking) -> dict:
    return {
        "bookingId": booking.id,
        "salonId": booking.salonId,
        "professionalId": booking.professionalId,
        "status": booking.status.value,
    }


async def _add_each(
    db: AsyncSession,
    user_ids: set[str],
    *,
    type: str,
    title: str,
    body: str,
    booking: Booking,
) -> list:
    return [
        await notifications_service.add(
            db,
            user_id,
            type=type,
            title=title,
            body=body,
            reference_id=booking.id,
            data=_data(booking),
        )
        for user_id in user_ids
    ]


async def on_created(db: AsyncSession, booking: Booking) -> list:
    """A client booked: both sides get a receipt/alert."""
    when = _when(booking)
    service = booking.service.name
    salon = booking.salon.name
    client = booking.client.fullName

    rows = await _add_each(
        db,
        {booking.clientId},
        type=notifications_service.BOOKING_CREATED,
        title="Réservation envoyée",
        body=(
            f"Votre demande pour {service} chez {salon} le {when} "
            "a bien été envoyée. En attente de confirmation."
        ),
        booking=booking,
    )
    rows += await _add_each(
        db,
        _salon_side_ids(booking),
        type=notifications_service.BOOKING_CREATED,
        title="Nouvelle réservation",
        body=f"{client} a réservé {service} le {when}.",
        booking=booking,
    )
    return rows


async def on_status_change(
    db: AsyncSession,
    booking: Booking,
    *,
    actor_id: Optional[str] = None,
) -> list:
    """Confirmed / refused / cancelled-completed-no-show (modified)."""
    status = booking.status
    if status == BookingStatus.CONFIRMED:
        type = notifications_service.BOOKING_CONFIRMED
        title = "Réservation confirmée"
        client_body = (
            f"{booking.salon.name} a confirmé votre rendez-vous "
            f"{booking.service.name} le {_when(booking)}."
        )
        salon_body = (
            f"Le rendez-vous de {booking.client.fullName} "
            f"({booking.service.name}) le {_when(booking)} est confirmé."
        )
    elif status == BookingStatus.REJECTED:
        type = notifications_service.BOOKING_REFUSED
        title = "Réservation refusée"
        client_body = (
            f"{booking.salon.name} n’a pas pu accepter votre demande du "
            f"{_when(booking)}."
        )
        salon_body = (
            f"La demande de {booking.client.fullName} pour "
            f"{booking.service.name} le {_when(booking)} a été refusée."
        )
    else:
        type = notifications_service.BOOKING_MODIFIED
        title = "Réservation modifiée"
        label = STATUS_LABELS.get(status, status.value.lower())
        client_body = (
            f"Votre rendez-vous chez {booking.salon.name} le {_when(booking)} "
            f"a été modifié ({label})."
        )
        salon_body = (
            f"Le rendez-vous de {booking.client.fullName} le {_when(booking)} "
            f"a été modifié ({label})."
        )

    client_ids = {booking.clientId}
    salon_ids = _salon_side_ids(booking)
    if actor_id:
        client_ids.discard(actor_id)
        salon_ids.discard(actor_id)

    rows = await _add_each(
        db,
        client_ids,
        type=type,
        title=title,
        body=client_body,
        booking=booking,
    )
    rows += await _add_each(
        db,
        salon_ids,
        type=type,
        title=title,
        body=salon_body,
        booking=booking,
    )
    return rows
