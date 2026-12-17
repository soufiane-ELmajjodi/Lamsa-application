"""Upsert the Moroccan city list into the City table (idempotent).

Usage (from backend-fastapi/):
    .venv/bin/python scripts/seed_cities.py
"""

from __future__ import annotations

import asyncio
import pathlib
import sys
import unicodedata

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))

from sqlalchemy import func, select  # noqa: E402

from app.data.cities import MOROCCAN_CITIES  # noqa: E402
from app.db import SessionLocal  # noqa: E402
from app.ids import cuid  # noqa: E402
from app.models import City  # noqa: E402


def slugify(value: str) -> str:
    normalized = unicodedata.normalize("NFD", value)
    stripped = "".join(ch for ch in normalized if unicodedata.category(ch) != "Mn")
    return (
        "".join(ch if ch.isalnum() else "-" for ch in stripped.lower())
        .replace("--", "-")
        .strip("-")
    )


async def main() -> None:
    added = 0
    async with SessionLocal() as db:
        existing = {
            row.lower()
            for row in (await db.scalars(select(City.name))).all()
        }
        slugs = set((await db.scalars(select(City.slug))).all())
        for name in dict.fromkeys(MOROCCAN_CITIES):
            if name.lower() in existing:
                continue
            slug = slugify(name)
            base = slug
            index = 2
            while slug in slugs:
                slug = f"{base}-{index}"
                index += 1
            db.add(City(id=cuid(), name=name, slug=slug))
            slugs.add(slug)
            existing.add(name.lower())
            added += 1
        await db.commit()
        total = await db.scalar(select(func.count()).select_from(City))
    print(f"Cities added: {added} — total: {total}")


if __name__ == "__main__":
    asyncio.run(main())
