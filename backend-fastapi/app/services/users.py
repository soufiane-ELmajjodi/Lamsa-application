"""Profile operations that touch the filesystem (avatar upload)."""

from __future__ import annotations

import uuid
from pathlib import Path
from typing import Optional

from sqlalchemy.ext.asyncio import AsyncSession

from ..config import settings
from ..errors import bad_request
from ..models import User
from .auth import public_user

_IMAGE_TYPES = {
    "image/jpeg": ".jpg",
    "image/png": ".png",
    "image/webp": ".webp",
}


def _remove_avatar_file(url: str) -> None:
    """Delete a file this API wrote under /uploads/avatars (never external)."""
    if not url.startswith("/uploads/avatars/"):
        return
    path = (settings.upload_path / url[len("/uploads/") :]).resolve()
    if settings.upload_path in path.parents:
        try:
            path.unlink()
        except OSError:
            pass


def _extension_for(content_type: Optional[str], filename: str) -> str:
    mime = (content_type or "").split(";")[0].strip().lower()
    extension = _IMAGE_TYPES.get(mime)
    if extension is None:
        suffix = Path(filename or "").suffix.lower()
        extension = {".jpg": ".jpg", ".jpeg": ".jpg", ".png": ".png", ".webp": ".webp"}.get(
            suffix
        )
    if extension is None:
        raise bad_request("Format de photo pris en charge : JPEG, PNG ou WebP.")
    return extension


async def save_avatar(
    db: AsyncSession,
    user: User,
    data: bytes,
    content_type: Optional[str],
    filename: str,
) -> dict:
    if not data:
        raise bad_request("Le fichier image est vide.")
    if len(data) > settings.MAX_UPLOAD_MB * 1024 * 1024:
        raise bad_request(f"La photo dépasse {settings.MAX_UPLOAD_MB} Mo.")

    extension = _extension_for(content_type, filename)
    folder = settings.upload_path / "avatars" / user.id
    folder.mkdir(parents=True, exist_ok=True)
    stored_name = f"{uuid.uuid4().hex}{extension}"
    (folder / stored_name).write_bytes(data)

    old_url = user.avatarUrl
    user.avatarUrl = f"/uploads/avatars/{user.id}/{stored_name}"
    await db.commit()
    await db.refresh(user)
    if old_url and old_url != user.avatarUrl:
        _remove_avatar_file(old_url)
    return public_user(user)


async def clear_avatar(db: AsyncSession, user: User) -> dict:
    old_url = user.avatarUrl
    user.avatarUrl = None
    await db.commit()
    await db.refresh(user)
    if old_url:
        _remove_avatar_file(old_url)
    return public_user(user)
