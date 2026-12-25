from __future__ import annotations

import asyncio
import re
from typing import Annotated, Optional

from fastapi import APIRouter, Depends, File, UploadFile
from pydantic import BaseModel, field_validator
from sqlalchemy import func, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from ..db import get_db
from ..deps import get_current_user
from ..errors import bad_request, conflict, unauthorized
from ..models import Booking, Favorite, RefreshToken, Review, Salon, User
from ..schemas.auth import normalize_moroccan_phone
from ..security import hash_password, verify_password
from ..services import users as users_service
from ..services.auth import public_user
from ..utils import data_response

router = APIRouter(prefix="/users", tags=["Users"])


class UpdateProfileIn(BaseModel):
    fullName: Optional[str] = None
    phone: Optional[str] = None

    @field_validator("fullName")
    @classmethod
    def _name(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        value = value.strip()
        if not 2 <= len(value) <= 120:
            raise ValueError("Nom trop court")
        return value

    @field_validator("phone")
    @classmethod
    def _phone(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        normalized = normalize_moroccan_phone(value)
        if normalized is None:
            raise ValueError("Numéro marocain invalide (ex. 0612345678)")
        return normalized


class ChangePasswordIn(BaseModel):
    currentPassword: str
    newPassword: str

    @field_validator("currentPassword")
    @classmethod
    def _current(cls, value: str) -> str:
        if not 1 <= len(value) <= 128:
            raise ValueError("Mot de passe actuel requis")
        return value

    @field_validator("newPassword")
    @classmethod
    def _new(cls, value: str) -> str:
        if len(value) < 8:
            raise ValueError("Le mot de passe doit contenir au moins 8 caractères")
        if len(value) > 128:
            raise ValueError("Mot de passe trop long")
        # bcrypt only accepts 72 UTF-8 bytes; reject earlier with a 400.
        if len(value.encode("utf-8")) > 72:
            raise ValueError("Mot de passe trop long (72 octets maximum)")
        if not re.search(r"[A-Za-z]", value):
            raise ValueError("Ajoutez au moins une lettre")
        if not re.search(r"\d", value):
            raise ValueError("Ajoutez au moins un chiffre")
        return value


@router.get("/me")
async def my_profile(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    profile = await db.scalar(select(User).where(User.id == user.id))
    if profile is None:
        raise unauthorized("Compte introuvable.")

    async def count(model, *filters) -> int:  # noqa: ANN001
        return int(await db.scalar(select(func.count()).select_from(model).where(*filters)) or 0)

    counts = {
        "bookings": await count(Booking, Booking.clientId == user.id),
        "favorites": await count(Favorite, Favorite.userId == user.id),
        "reviews": await count(Review, Review.clientId == user.id),
        "salons": await count(Salon, Salon.ownerId == user.id),
    }
    return data_response({**public_user(profile), "counts": counts})


@router.patch("/me")
async def update_profile(
    payload: UpdateProfileIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    data = payload.model_dump(exclude_unset=True)

    if data.get("phone"):
        taken = await db.scalar(
            select(User.id).where(User.phone == data["phone"], User.id != user.id)
        )
        if taken is not None:
            raise conflict("Ce numéro est déjà utilisé.")

    profile = await db.scalar(select(User).where(User.id == user.id))
    if profile is None:
        raise unauthorized("Compte introuvable.")
    previous_phone = profile.phone
    if "fullName" in data:
        if data["fullName"] is None:
            # Explicit null must not clear the NOT NULL fullName column.
            data.pop("fullName")
    if "phone" in data and data["phone"] is None:
        # A phone-only account would lose its sole login identifier.
        if not profile.email:
            raise bad_request(
                "Impossible de supprimer le numéro : ajoutez d’abord un e-mail."
            )
    for field in ("fullName", "phone"):
        if field in data:
            setattr(profile, field, data[field])
    if "phone" in data and profile.phone != previous_phone:
        # A new phone number has not been verified by OTP yet.
        profile.phoneVerifiedAt = None

    await db.commit()
    await db.refresh(profile)
    return data_response(public_user(profile))


@router.post("/me/avatar")
async def upload_avatar(
    file: Annotated[UploadFile, File()],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    # Read in bounded chunks: never buffer an arbitrarily large upload in
    # memory before the size check rejects it.
    from ..config import settings

    limit = settings.MAX_UPLOAD_MB * 1024 * 1024
    chunks: list[bytes] = []
    total = 0
    while True:
        chunk = await file.read(1024 * 1024)
        if not chunk:
            break
        chunks.append(chunk)
        total += len(chunk)
        if total > limit:
            raise bad_request(f"La photo dépasse {settings.MAX_UPLOAD_MB} Mo.")
    data = b"".join(chunks)
    return data_response(
        await users_service.save_avatar(
            db, user, data, file.content_type, file.filename or "avatar"
        )
    )


@router.delete("/me/avatar")
async def delete_avatar(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await users_service.clear_avatar(db, user))


@router.patch("/me/password", status_code=204)
async def change_password(
    payload: ChangePasswordIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    from fastapi import Response

    profile = await db.scalar(select(User).where(User.id == user.id))
    if profile is None:
        raise unauthorized("Compte introuvable.")

    valid = await asyncio.to_thread(
        verify_password, payload.currentPassword, profile.passwordHash
    )
    if not valid:
        raise unauthorized("Mot de passe actuel incorrect.")

    profile.passwordHash = await asyncio.to_thread(hash_password, payload.newPassword)
    await db.execute(
        update(RefreshToken)
        .where(RefreshToken.userId == user.id, RefreshToken.revokedAt.is_(None))
        .values(revokedAt=func.now())
    )
    await db.commit()
    return Response(status_code=204)
