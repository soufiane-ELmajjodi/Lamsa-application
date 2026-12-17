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
    """Employee logins inherit their owner's BUSINESS subscription."""
    if user.role != Role.PROFESSIONAL:
        raise forbidden("Cet espace est réservé aux comptes employés.")
    owner = await db.scalar(
        select(User)
        .join(Salon, Salon.ownerId == User.id)
        .join(Professional, Professional.salonId == Salon.id)
        .where(Professional.userId == user.id)
    )
    if owner is not None:
        await subscriptions_service.require_feature(
            db, owner, "employee_accounts"
        )
    return user
