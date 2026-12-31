"""FastAPI dependencies for subscription and plan-feature permissions."""

from __future__ import annotations

from fastapi import Depends
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from .db import get_db
from .deps import get_current_user
from .errors import forbidden
from .models import Professional, Role, Salon, User
from .services import subscriptions as subscriptions_service


async def active_professional(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> User:
    await subscriptions_service.require_active_subscription(db, user)
    return user


def require_plan_feature(feature_key: str):
    async def dependency(
        user: User = Depends(get_current_user),
        db: AsyncSession = Depends(get_db),
    ) -> User:
        await subscriptions_service.require_feature(db, user, feature_key)
        return user

    return dependency



async def active_employee(
    user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)
) -> User:
    """Employee logins inherit their owner's BUSINESS subscription.

    Fails closed: a deactivated professional profile (or inactive owner) is
    rejected even though the linked User account is still active.
    """
    if user.role != Role.PROFESSIONAL:
        raise forbidden("Cet espace est réservé aux comptes employés.")
    row = (
        await db.execute(
            select(Professional.isActive, User)
            .join(Salon, Salon.id == Professional.salonId)
            .join(User, User.id == Salon.ownerId)
            .where(Professional.userId == user.id)
        )
    ).first()
    if row is None or not row[0]:
        raise forbidden("Ce compte employé est désactivé.")
    owner = row[1]
    if not owner.isActive:
        raise forbidden("Ce compte employé est désactivé.")
    return user
