from __future__ import annotations

from typing import Optional

from fastapi import Depends
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from .config import settings
from .db import get_db
from .errors import email_not_verified, forbidden, unauthorized
from .models import Role, User
from .security import verify_access_token
from .verification import is_user_verified

bearer_scheme = HTTPBearer(auto_error=False)


async def _resolve_user(
    credentials: Optional[HTTPAuthorizationCredentials],
    db: AsyncSession,
) -> User:
    if credentials is None or not credentials.credentials:
        raise unauthorized()
    payload = verify_access_token(credentials.credentials)
    user = await db.scalar(select(User).where(User.id == payload["sub"]))
    if user is None:
        raise unauthorized("Compte introuvable.")
    if not user.isActive:
        raise forbidden("Ce compte est désactivé.")
    if settings.AUTH_REQUIRE_EMAIL_VERIFICATION and not is_user_verified(user):
        raise email_not_verified(
            "Vérifiez votre compte pour accéder à l’application.",
            {"email": user.email, "phone": user.phone},
        )
    return user


async def get_current_user(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(bearer_scheme),
    db: AsyncSession = Depends(get_db),
) -> User:
    return await _resolve_user(credentials, db)


async def get_optional_user(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(bearer_scheme),
    db: AsyncSession = Depends(get_db),
) -> Optional[User]:
    if credentials is None or not credentials.credentials:
        return None
    return await _resolve_user(credentials, db)


def require_roles(*roles: Role):
    async def dependency(user: User = Depends(get_current_user)) -> User:
        if user.role not in roles:
            raise forbidden("Votre compte n’a pas accès à cette ressource.")
        return user

    return dependency
