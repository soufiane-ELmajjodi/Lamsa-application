"""Public visibility rules for salons.

The database deliberately keeps development/demo records (never deleted), but
the public catalogue must only expose real, registered establishments. Every
public salon query goes through these conditions:

* the salon is APPROVED (immediately at sign-up while AUTO_APPROVE_NEW_SALONS
  is on, otherwise after an administrator review);
* its owner account is active and is a salon owner/admin;
* the owner is not a seeded demo account (reserved e-mail domain).

A salon with no active service is still listed (price shows as "Prix sur
demande"); pass ``require_active_service=True`` for callers that need a
bookable listing.
"""

from __future__ import annotations

from sqlalchemy import and_, exists, not_, or_, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import aliased
from sqlalchemy.sql.elements import ColumnElement

from ..config import settings
from ..models import Role, Salon, SalonStatus, Service, User


def public_salon_conditions(
    *, require_active_service: bool = False
) -> list[ColumnElement[bool]]:
    owner_conditions = [
        User.id == Salon.ownerId,
        User.isActive.is_(True),
        User.role.in_([Role.SALON_OWNER, Role.ADMIN]),
    ]
    if settings.demo_email_domain:
        # Phone-only accounts have no e-mail: IS NULL must stay visible
        # (NOT (NULL ILIKE …) evaluates to NULL, which EXISTS treats as false).
        owner_conditions.append(
            or_(
                User.email.is_(None),
                not_(User.email.ilike(f"%@{settings.demo_email_domain}")),
            )
        )

    conditions: list[ColumnElement[bool]] = [
        Salon.status == SalonStatus.APPROVED,
        exists().where(and_(*owner_conditions)),
    ]
    if require_active_service:
        # Alias the table: some callers (e.g. /services) already select from
        # Service, and an unaliased EXISTS would auto-correlate to the outer
        # query and lose its FROM clause.
        active_service = aliased(Service)
        conditions.append(
            exists().where(
                and_(
                    active_service.salonId == Salon.id,
                    active_service.isActive.is_(True),
                )
            )
        )
    return conditions


async def salon_is_public(db: AsyncSession, salon_id: str) -> bool:
    return bool(
        await db.scalar(
            select(
                exists().where(
                    and_(Salon.id == salon_id, *public_salon_conditions())
                )
            )
        )
    )
