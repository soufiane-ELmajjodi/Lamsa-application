"""Google Maps discovery: import real barbers / hairdressers / massage places.

The client home page is city-scoped. Instead of inventing listings, an admin
can import the establishments Google Maps knows for a city; they land in the
Salon table as PENDING fiches (reviewed like any other listing) owned by a
dedicated system account, with their Google provenance kept explicit.
"""

from __future__ import annotations

import secrets
from datetime import datetime, timezone
from typing import Any, Optional

from sqlalchemy import func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from ..config import settings
from ..errors import bad_request, not_found
from ..ids import cuid
from ..models import Audience, City, Role, Salon, SalonStatus, User
from ..schemas.auth import normalize_moroccan_phone
from ..security import hash_password
from ..utils import unique_slug
from . import google_places


# Each entry maps one home-page section to a Google query and the Lamsa
# business category stored on the imported salon. The audience drives the
# Men/Women selector and the section filter in the app.
DISCOVERY_CATEGORIES: dict[str, dict[str, Any]] = {
    "barber-men": {
        "label": "Barbiers homme",
        "query": "barbier homme",
        "audience": Audience.MEN,
        "businessCategory": "barber",
    },
    "hair-women": {
        "label": "Coiffure femme",
        "query": "salon de coiffure femme",
        "audience": Audience.WOMEN,
        "businessCategory": "hairdresser",
    },
    "massage": {
        "label": "Massage & bien-être",
        "query": "massage spa",
        "audience": Audience.ALL,
        "businessCategory": "massage",
    },
}

DEFAULT_DISCOVERY_CATEGORIES = tuple(DISCOVERY_CATEGORIES)


def category_keys() -> list[str]:
    return list(DISCOVERY_CATEGORIES)


def _category(key: str) -> dict[str, Any]:
    definition = DISCOVERY_CATEGORIES.get(key)
    if definition is None:
        raise bad_request(
            f"Catégorie de découverte inconnue : {key}. "
            f"Valeurs acceptées : {', '.join(DISCOVERY_CATEGORIES)}."
        )
    return definition


async def _ensure_discovery_owner(db: AsyncSession) -> User:
    """System account that owns every imported fiche.

    The public visibility rules require an active salon-owner account, so a
    Google import cannot be ownerless. The account has no usable password.
    """
    email = settings.DISCOVERY_OWNER_EMAIL.strip().lower()
    owner = await db.scalar(select(User).where(func.lower(User.email) == email))
    if owner is not None:
        # Never hand imported listings to an unrelated account that happens to
        # use the configured address (e.g. a CLIENT registration).
        if owner.role not in (Role.SALON_OWNER, Role.ADMIN):
            raise bad_request(
                "Le compte de découverte configuré n’a pas le rôle propriétaire de salon."
            )
        if not owner.isActive:
            owner.isActive = True
        return owner

    owner = User(
        id=cuid(),
        fullName=settings.DISCOVERY_OWNER_NAME.strip() or "Lamsa Découverte",
        email=email,
        phone=None,
        passwordHash=hash_password(secrets.token_urlsafe(48)),
        role=Role.SALON_OWNER,
        isActive=True,
    )
    db.add(owner)
    await db.flush()
    return owner


async def _resolve_city(db: AsyncSession, city_name: str) -> City:
    name = city_name.strip()
    city = await db.scalar(
        select(City).where(
            or_(
                func.lower(City.name) == name.lower(),
                func.lower(City.slug) == name.lower().replace(" ", "-"),
            )
        )
    )
    if city is None:
        raise not_found(f"Ville introuvable : {name}.")
    return city


def _place_phone(raw: Optional[str]) -> Optional[str]:
    if not raw:
        return None
    return normalize_moroccan_phone(raw)


async def import_google_places(
    db: AsyncSession,
    *,
    city_name: str,
    categories: Optional[list[str]] = None,
    limit_per_category: int = 10,
    auto_approve: Optional[bool] = None,
) -> dict[str, Any]:
    """Search Google Maps for a city and upsert the results as Salon fiches."""
    google_places.ensure_configured()  # raises a clear 503 when the key is missing

    selected = categories or list(DEFAULT_DISCOVERY_CATEGORIES)
    definitions = [(key, _category(key)) for key in selected]

    city = await _resolve_city(db, city_name)
    owner = await _ensure_discovery_owner(db)
    approve = (
        settings.AUTO_APPROVE_GOOGLE_IMPORTS if auto_approve is None else auto_approve
    )

    created: list[dict[str, Any]] = []
    refreshed: list[dict[str, Any]] = []
    skipped: list[dict[str, str]] = []

    for key, definition in definitions:
        places = await google_places.search_text(
            f"{definition['query']} {city.name} Maroc",
            latitude=city.latitude,
            longitude=city.longitude,
            radius_km=30,
            limit=limit_per_category,
        )

        for place in places:
            if place.get("businessStatus") not in (None, "OPERATIONAL"):
                skipped.append({"name": place["name"], "reason": "closed"})
                continue

            existing = await db.scalar(
                select(Salon).where(Salon.googlePlaceId == place["placeId"])
            )
            if existing is not None:
                # Refresh a fiche that has not been reviewed yet; never
                # overwrite an approved listing an admin may have edited.
                if existing.status == SalonStatus.PENDING:
                    existing.name = place["name"]
                    existing.address = place["address"] or existing.address
                    existing.district = place.get("district") or existing.district
                    existing.latitude = place.get("latitude") or existing.latitude
                    existing.longitude = place.get("longitude") or existing.longitude
                    existing.phone = _place_phone(place.get("phone")) or existing.phone
                    existing.googleMapsUrl = place.get("googleMapsUrl") or existing.googleMapsUrl
                    existing.googleRating = place.get("rating")
                    existing.googleRatingCount = place.get("ratingCount") or 0
                    existing.importedAt = datetime.now(timezone.utc)
                    # A place can answer several queries (e.g. a spa that also
                    # does massage): keep every matching section.
                    categories = set(existing.businessCategories or [])
                    categories.add(definition["businessCategory"])
                    existing.businessCategories = sorted(categories)
                    if existing.audience != definition["audience"]:
                        existing.audience = Audience.ALL
                    refreshed.append(
                        {
                            "id": existing.id,
                            "name": existing.name,
                            "category": key,
                            "status": existing.status.value,
                        }
                    )
                else:
                    skipped.append({"name": place["name"], "reason": "already_imported"})
                continue

            # Do not duplicate an establishment that is already registered on
            # Lamsa under the same name in that city.
            already_listed = await db.scalar(
                select(Salon.id).where(
                    func.lower(Salon.name) == place["name"].lower(),
                    Salon.cityId == city.id,
                )
            )
            if already_listed is not None:
                skipped.append({"name": place["name"], "reason": "already_in_lhla9"})
                continue

            salon = Salon(
                id=cuid(),
                ownerId=owner.id,
                name=place["name"],
                slug=await unique_slug(db, Salon, place["name"]),
                description=None,
                address=place["address"] or f"{city.name}, Maroc",
                district=place.get("district"),
                cityId=city.id,
                latitude=place.get("latitude"),
                longitude=place.get("longitude"),
                phone=_place_phone(place.get("phone")),
                coverImage=None,
                businessCategories=[definition["businessCategory"]],
                specialties=[],
                audience=definition["audience"],
                status=SalonStatus.APPROVED if approve else SalonStatus.PENDING,
                timezone=settings.DEFAULT_TIMEZONE,
                source="GOOGLE",
                googlePlaceId=place["placeId"],
                googleMapsUrl=place.get("googleMapsUrl"),
                googleRating=place.get("rating"),
                googleRatingCount=place.get("ratingCount") or 0,
                importedAt=datetime.now(timezone.utc),
            )
            db.add(salon)
            # Flush so the next slug lookup (autoflush is off) sees this row.
            await db.flush()
            created.append(
                {
                    "id": salon.id,
                    "name": salon.name,
                    "category": key,
                    "status": salon.status.value,
                }
            )

    await db.commit()

    return {
        "city": {"id": city.id, "name": city.name, "slug": city.slug},
        "autoApproved": approve,
        "created": created,
        "refreshed": refreshed,
        "skipped": skipped,
        "counts": {
            "created": len(created),
            "refreshed": len(refreshed),
            "skipped": len(skipped),
        },
    }
