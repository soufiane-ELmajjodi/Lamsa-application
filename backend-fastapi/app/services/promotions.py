"""Owner promotions and discounts, applied to bookings server-side."""

from __future__ import annotations

from datetime import datetime, timezone
from decimal import Decimal, ROUND_HALF_UP
from typing import Optional

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..errors import bad_request, conflict, not_found
from ..ids import cuid
from ..models import Promotion, Salon, Service, User
from ..services.salons import assert_salon_access
from ..timeutil import parse_iso_date
from ..utils import iso, money

KINDS = ("PROMOTION", "DISCOUNT")
DISCOUNT_TYPES = ("PERCENT", "FIXED")


def _now() -> datetime:
    return datetime.now(timezone.utc)


def promotion_json(row: Promotion) -> dict:
    now = _now()
    if not row.isActive:
        status = "INACTIVE"
    elif row.startsAt > now:
        status = "SCHEDULED"
    elif row.endsAt <= now:
        status = "EXPIRED"
    else:
        status = "ACTIVE"
    return {
        "id": row.id,
        "salonId": row.salonId,
        "serviceId": row.serviceId,
        "title": row.title,
        "description": row.description,
        "kind": row.kind,
        "discountType": row.discountType,
        "value": money(row.value) or 0,
        "startsAt": iso(row.startsAt),
        "endsAt": iso(row.endsAt),
        "isActive": row.isActive,
        "status": status,
        "service": (
            {"id": row.service.id, "name": row.service.name}
            if row.service is not None
            else None
        ),
        "createdAt": iso(row.createdAt),
        "updatedAt": iso(row.updatedAt),
    }


def _parse_moment(value: str) -> datetime:
    raw = value.strip()
    if raw.endswith("Z"):
        raw = raw[:-1] + "+00:00"
    try:
        parsed = datetime.fromisoformat(raw)
    except ValueError:
        raise bad_request("Date invalide.")
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=timezone.utc)
    return parsed.astimezone(timezone.utc)


def _validate_payload(kind: str, discount_type: str, value: Decimal) -> None:
    if kind not in KINDS:
        raise bad_request("Type de promotion invalide.")
    if discount_type not in DISCOUNT_TYPES:
        raise bad_request("Type de réduction invalide.")
    if value <= 0:
        raise bad_request("La réduction doit être supérieure à zéro.")
    if discount_type == "PERCENT" and value > 90:
        raise bad_request("Une réduction en pourcentage ne peut pas dépasser 90 %.")
    if discount_type == "FIXED" and value > 100000:
        raise bad_request("Montant de réduction invalide.")


async def _service_for_salon(
    db: AsyncSession, salon_id: str, service_id: Optional[str]
) -> Optional[Service]:
    if not service_id:
        return None
    service = await db.scalar(
        select(Service).where(Service.id == service_id, Service.salonId == salon_id)
    )
    if service is None:
        raise conflict("Cette prestation n’appartient pas à ce salon.")
    return service


async def list_promotions(db: AsyncSession, user: User, salon_id: str) -> list[dict]:
    salon = await assert_salon_access(db, salon_id, user)
    rows = (
        await db.scalars(
            select(Promotion)
            .options(selectinload(Promotion.service))
            .where(Promotion.salonId == salon.id)
            .order_by(Promotion.createdAt.desc())
        )
    ).all()
    return [promotion_json(row) for row in rows]


async def create_promotion(db: AsyncSession, user: User, salon_id: str, payload) -> dict:
    salon = await assert_salon_access(db, salon_id, user)
    _validate_payload(payload.kind, payload.discountType, payload.value)
    starts_at = _parse_moment(payload.startsAt)
    ends_at = _parse_moment(payload.endsAt)
    if ends_at <= starts_at:
        raise bad_request("La date de fin doit être après la date de début.")
    service = await _service_for_salon(db, salon.id, payload.serviceId)
    row = Promotion(
        id=cuid(),
        salonId=salon.id,
        serviceId=service.id if service else None,
        title=payload.title,
        description=payload.description or None,
        kind=payload.kind,
        discountType=payload.discountType,
        value=payload.value,
        startsAt=starts_at,
        endsAt=ends_at,
        isActive=payload.isActive,
    )
    db.add(row)
    await db.commit()
    row = await db.scalar(
        select(Promotion)
        .options(selectinload(Promotion.service))
        .where(Promotion.id == row.id)
    )
    return promotion_json(row)


async def update_promotion(
    db: AsyncSession, user: User, promotion_id: str, payload
) -> dict:
    row = await db.scalar(
        select(Promotion)
        .options(selectinload(Promotion.service))
        .where(Promotion.id == promotion_id)
    )
    if row is None:
        raise not_found("Promotion introuvable.")
    await assert_salon_access(db, row.salonId, user)
    data = payload.model_dump(exclude_unset=True)
    if "serviceId" in data:
        service = await _service_for_salon(db, row.salonId, data["serviceId"])
        row.serviceId = service.id if service else None
    for field in ("title", "description", "kind", "discountType", "value", "isActive"):
        if field in data and data[field] is not None:
            setattr(row, field, data[field])
    if "startsAt" in data and data["startsAt"] is not None:
        row.startsAt = _parse_moment(data["startsAt"])
    if "endsAt" in data and data["endsAt"] is not None:
        row.endsAt = _parse_moment(data["endsAt"])
    _validate_payload(row.kind, row.discountType, row.value)
    if row.endsAt <= row.startsAt:
        raise bad_request("La date de fin doit être après la date de début.")
    await db.commit()
    row = await db.scalar(
        select(Promotion)
        .options(selectinload(Promotion.service))
        .where(Promotion.id == promotion_id)
    )
    return promotion_json(row)


async def delete_promotion(db: AsyncSession, user: User, promotion_id: str) -> None:
    row = await db.scalar(select(Promotion).where(Promotion.id == promotion_id))
    if row is None:
        raise not_found("Promotion introuvable.")
    await assert_salon_access(db, row.salonId, user)
    await db.delete(row)
    await db.commit()


def _discount_amount(promotion: Promotion, price: Decimal) -> Decimal:
    if promotion.discountType == "PERCENT":
        amount = price * promotion.value / Decimal("100")
    else:
        amount = promotion.value
    if amount > price:
        amount = price
    return amount.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


async def active_promotions(
    db: AsyncSession, salon_id: str, at: Optional[datetime] = None
) -> list[Promotion]:
    """Currently running promotions for a salon, gated by the owner's plan."""
    moment = at or _now()
    from . import subscriptions as subscriptions_service

    owner = await db.scalar(
        select(User)
        .join(Salon, Salon.ownerId == User.id)
        .where(Salon.id == salon_id)
    )
    if owner is None or not await subscriptions_service.has_feature(
        db, owner, "promotions"
    ):
        return []
    rows = (
        await db.scalars(
            select(Promotion)
            .where(
                Promotion.salonId == salon_id,
                Promotion.isActive.is_(True),
                Promotion.startsAt <= moment,
                Promotion.endsAt > moment,
            )
            .order_by(Promotion.createdAt.asc())
        )
    ).all()
    return list(rows)


def public_promotion_json(row: Promotion) -> dict:
    """Client-facing promotion details shown during booking."""
    return {
        "id": row.id,
        "serviceId": row.serviceId,
        "title": row.title,
        "description": row.description,
        "kind": row.kind,
        "discountType": row.discountType,
        "value": money(row.value) or 0,
        "startsAt": iso(row.startsAt),
        "endsAt": iso(row.endsAt),
    }


async def best_discount(
    db: AsyncSession,
    salon_id: str,
    service_id: str,
    price: Decimal,
    at: datetime,
) -> tuple[Decimal, Decimal, Optional[Promotion]]:
    """Return ``(final_price, discount, promotion)`` for the best active offer."""
    # A downgraded salon can no longer manage/disable its promotions, so old
    # offers must stop discounting bookings once the feature is gone.
    rows = [
        row
        for row in await active_promotions(db, salon_id, at)
        if row.serviceId is None or row.serviceId == service_id
    ]
    best: Optional[Promotion] = None
    best_amount = Decimal("0")
    for row in rows:
        amount = _discount_amount(row, price)
        # A service-specific offer wins ties over a salon-wide offer.
        if amount > best_amount or (
            amount == best_amount
            and best is not None
            and best.serviceId is None
            and row.serviceId is not None
        ):
            best = row
            best_amount = amount
    if best is None or best_amount <= 0:
        return price, Decimal("0"), None
    return (price - best_amount).quantize(Decimal("0.01")), best_amount, best
