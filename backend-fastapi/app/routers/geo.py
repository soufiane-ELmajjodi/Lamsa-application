"""Client geolocation → Lamsa city.

The Flutter app sends the GPS position obtained with geolocator; this endpoint
returns the matching city from our own City table. Matching is local (nearest
city with coordinates) and falls back to Google reverse geocoding when the
nearest known city is far away.
"""

from __future__ import annotations

import math
import unicodedata
from typing import Optional

from fastapi import APIRouter, Depends, Query
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from ..db import get_db
from ..models import City
from ..services import google_places
from ..utils import data_response

router = APIRouter(prefix="/geo", tags=["Geo"])

# Beyond this distance we no longer trust "nearest seeded city": call Google
# to get the actual locality name first.
_NEAREST_CONFIDENCE_KM = 35.0


def _distance_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    radius = 6371.0
    d_lat = math.radians(lat2 - lat1)
    d_lng = math.radians(lng2 - lng1)
    a = (
        math.sin(d_lat / 2) ** 2
        + math.cos(math.radians(lat1))
        * math.cos(math.radians(lat2))
        * math.sin(d_lng / 2) ** 2
    )
    return radius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def _normalize(value: str) -> str:
    decomposed = unicodedata.normalize("NFD", value)
    stripped = "".join(ch for ch in decomposed if unicodedata.category(ch) != "Mn")
    return " ".join(
        stripped.lower().replace("-", " ").replace("'", " ").split()
    )


def _city_json(city: City) -> dict:
    return {
        "id": city.id,
        "name": city.name,
        "slug": city.slug,
        "region": city.region,
        "latitude": city.latitude,
        "longitude": city.longitude,
    }


@router.get("/locate")
async def locate_city(
    lat: float = Query(ge=-90, le=90),
    lng: float = Query(ge=-180, le=180),
    db: AsyncSession = Depends(get_db),
) -> dict:
    cities = (await db.scalars(select(City))).all()

    nearest: Optional[City] = None
    nearest_distance = math.inf
    for city in cities:
        if city.latitude is None or city.longitude is None:
            continue
        distance = _distance_km(lat, lng, city.latitude, city.longitude)
        if distance < nearest_distance:
            nearest = city
            nearest_distance = distance

    if nearest is not None and nearest_distance <= _NEAREST_CONFIDENCE_KM:
        return data_response(
            {
                "city": _city_json(nearest),
                "distanceKm": round(nearest_distance, 1),
                "matchedBy": "nearest",
            }
        )

    if google_places.is_configured():
        try:
            candidates = await google_places.reverse_geocode(lat, lng)
        except Exception:  # noqa: BLE001 — geocoding is best-effort here
            candidates = []
        by_name = {_normalize(city.name): city for city in cities}
        for candidate in candidates:
            city = by_name.get(_normalize(candidate))
            if city is not None:
                distance = (
                    _distance_km(lat, lng, city.latitude, city.longitude)
                    if city.latitude is not None and city.longitude is not None
                    else None
                )
                return data_response(
                    {
                        "city": _city_json(city),
                        "distanceKm": round(distance, 1) if distance is not None else None,
                        "matchedBy": "geocode",
                    }
                )

    if nearest is not None:
        return data_response(
            {
                "city": _city_json(nearest),
                "distanceKm": round(nearest_distance, 1),
                "matchedBy": "nearest",
            }
        )

    return data_response({"city": None, "distanceKm": None, "matchedBy": None})
