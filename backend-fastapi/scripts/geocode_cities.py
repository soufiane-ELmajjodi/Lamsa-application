"""Fill missing City latitude/longitude from the Google Geocoding API.

Usage (from backend-fastapi/):
    .venv/bin/python scripts/geocode_cities.py

The /api/v1/geo/locate endpoint matches the client's GPS position to the
nearest city that has coordinates. Running this once makes that matching work
for the whole Moroccan city list.
"""

from __future__ import annotations

import asyncio
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))

from sqlalchemy import select  # noqa: E402

from app.db import SessionLocal  # noqa: E402
from app.models import City  # noqa: E402
from app.services import google_places  # noqa: E402


async def main() -> int:
    google_places.ensure_configured()
    updated = 0
    failed: list[str] = []

    async with SessionLocal() as db:
        cities = (
            await db.scalars(
                select(City).where(
                    (City.latitude.is_(None)) | (City.longitude.is_(None))
                )
            )
        ).all()
        print(f"{len(cities)} ville(s) sans coordonnées.")

        for city in cities:
            coordinates = await google_places.geocode_address(f"{city.name}, Maroc")
            if coordinates is None:
                failed.append(city.name)
                continue
            city.latitude, city.longitude = coordinates
            updated += 1
            print(f"  ✔ {city.name} → {coordinates[0]:.4f}, {coordinates[1]:.4f}")
            # Stay well under the Geocoding API per-second quota.
            await asyncio.sleep(0.1)

        await db.commit()

    print(f"\n{updated} ville(s) géocodée(s).")
    if failed:
        print("Non trouvées : " + ", ".join(failed))
    return 0


if __name__ == "__main__":
    raise SystemExit(asyncio.run(main()))
