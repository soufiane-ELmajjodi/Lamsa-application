"""Seed a few discovery posts from the existing salon photos.

Usage (from backend-fastapi/):
    .venv/bin/python scripts/seed_posts.py

Development only: it reuses already-uploaded photos and never creates media.
"""

from __future__ import annotations

import asyncio
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))

from sqlalchemy import func, select  # noqa: E402
from sqlalchemy.orm import selectinload  # noqa: E402

from app.db import SessionLocal  # noqa: E402
from app.ids import cuid  # noqa: E402
from app.models import Post, Salon  # noqa: E402

THEMES = {
    "barber": "barbe",
    "hairdresser": "coiffure-femme",
    "beauty": "soins-visage",
    "massage": "massage",
    "spa": "massage",
    "facial": "soins-visage",
    "nails": "onglerie",
    "lashes_brows": "epilation",
    "body": "massage",
}


async def main() -> None:
    created = 0
    async with SessionLocal() as db:
        salons = (
            await db.scalars(
                select(Salon).options(selectinload(Salon.images))
            )
        ).all()
        for salon in salons:
            existing = await db.scalar(
                select(func.count()).select_from(Post).where(Post.salonId == salon.id)
            )
            if existing:
                continue
            media = [image.url for image in sorted(salon.images, key=lambda i: i.position)]
            if not media and salon.coverImage:
                media = [salon.coverImage]
            if not media:
                continue
            caption = salon.description or (
                ", ".join(salon.specialties[:3])
                if salon.specialties
                else f"Découvrez {salon.name}."
            )
            category = salon.businessCategories[0] if salon.businessCategories else None
            theme = THEMES.get(category or "")
            for url in media[:2]:
                db.add(
                    Post(
                        id=cuid(),
                        salonId=salon.id,
                        authorId=salon.ownerId,
                        mediaUrl=url,
                        mediaType="IMAGE",
                        caption=caption[:2200],
                        theme=theme,
                    )
                )
                created += 1
        await db.commit()
    print(f"✔ {created} publication(s) de démonstration créée(s).")


if __name__ == "__main__":
    asyncio.run(main())
