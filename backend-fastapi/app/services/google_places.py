"""Thin server-side client for the Google Maps Platform APIs we use.

Only two calls are needed by the discovery feature:

* Places API (New) — ``places:searchText`` for barbers / hairdressers / massage
  places in a given city.
* Geocoding API — reverse geocoding to turn the client's GPS position into a
  city name.

The key never leaves the backend: Flutter only talks to our own API.
"""

from __future__ import annotations

import logging
from typing import Any, Optional

import httpx

from ..config import settings
from ..errors import not_configured, upstream_error

logger = logging.getLogger("lhla9.google")

PLACES_SEARCH_URL = "https://places.googleapis.com/v1/places:searchText"
GEOCODING_URL = "https://maps.googleapis.com/maps/api/geocode/json"

# Text Search (New) field mask. Keep it narrow: Google bills by the SKU of the
# most expensive field requested, and we only need the discovery card data.
_FIELD_MASK = ",".join(
    [
        "places.id",
        "places.displayName",
        "places.formattedAddress",
        "places.location",
        "places.rating",
        "places.userRatingCount",
        "places.googleMapsUri",
        "places.businessStatus",
        "places.addressComponents",
        "places.nationalPhoneNumber",
        "places.websiteUri",
        "places.types",
    ]
)

_TIMEOUT = httpx.Timeout(12.0, connect=5.0)


def is_configured() -> bool:
    return bool(settings.GOOGLE_MAPS_API_KEY.strip())


def _require_key() -> str:
    key = settings.GOOGLE_MAPS_API_KEY.strip()
    if not key:
        raise not_configured(
            "Google Maps n’est pas configuré. Ajoutez GOOGLE_MAPS_API_KEY "
            "dans backend-fastapi/.env."
        )
    return key


def ensure_configured() -> None:
    """Raise a public 503 when the Google key is missing."""
    _require_key()


def _text(value: Any) -> Optional[str]:
    """Places API (New) localizes strings as {"text": "...", "languageCode": ...}."""
    if isinstance(value, dict):
        text = value.get("text")
        return text.strip() if isinstance(text, str) and text.strip() else None
    if isinstance(value, str):
        return value.strip() or None
    return None


def _district_from_components(components: Any) -> Optional[str]:
    if not isinstance(components, list):
        return None
    wanted = ("sublocality_level_1", "sublocality", "neighborhood")
    for component in components:
        if not isinstance(component, dict):
            continue
        types = component.get("types") or []
        if any(kind in types for kind in wanted):
            return component.get("longText") or component.get("shortText")
    return None


def _normalize_place(place: dict[str, Any]) -> Optional[dict[str, Any]]:
    place_id = place.get("id")
    name = _text(place.get("displayName"))
    if not isinstance(place_id, str) or not place_id or not name:
        return None

    location = place.get("location") or {}
    latitude = location.get("latitude")
    longitude = location.get("longitude")
    rating = place.get("rating")
    rating_count = place.get("userRatingCount")

    return {
        "placeId": place_id.removeprefix("places/"),
        "name": name,
        "address": _text(place.get("formattedAddress")) or "",
        "district": _district_from_components(place.get("addressComponents")),
        "latitude": float(latitude) if isinstance(latitude, (int, float)) else None,
        "longitude": float(longitude) if isinstance(longitude, (int, float)) else None,
        "phone": _text(place.get("nationalPhoneNumber")),
        "website": _text(place.get("websiteUri")),
        "rating": round(float(rating), 1) if isinstance(rating, (int, float)) else None,
        "ratingCount": int(rating_count) if isinstance(rating_count, int) else 0,
        "googleMapsUrl": _text(place.get("googleMapsUri")),
        "businessStatus": place.get("businessStatus"),
        "types": [kind for kind in place.get("types") or [] if isinstance(kind, str)],
    }


async def search_text(
    text_query: str,
    *,
    latitude: Optional[float] = None,
    longitude: Optional[float] = None,
    radius_km: float = 25.0,
    limit: int = 10,
) -> list[dict[str, Any]]:
    """Search Places (New) and return normalized, operational establishments."""
    key = _require_key()
    payload: dict[str, Any] = {
        "textQuery": text_query,
        "languageCode": settings.GOOGLE_MAPS_LANGUAGE,
        "regionCode": settings.GOOGLE_MAPS_REGION,
        "pageSize": max(1, min(limit, 20)),
    }
    if latitude is not None and longitude is not None:
        payload["locationBias"] = {
            "circle": {
                "center": {"latitude": latitude, "longitude": longitude},
                "radius": float(radius_km * 1000),
            }
        }

    headers = {
        "Content-Type": "application/json",
        "X-Goog-Api-Key": key,
        "X-Goog-FieldMask": _FIELD_MASK,
    }
    try:
        async with httpx.AsyncClient(timeout=_TIMEOUT) as client:
            response = await client.post(PLACES_SEARCH_URL, json=payload, headers=headers)
    except httpx.HTTPError as exc:
        logger.warning("Google Places unreachable: %s", exc)
        raise upstream_error("Google Maps est injoignable pour le moment.") from exc

    if response.status_code >= 400:
        message = "requête refusée"
        try:
            error_body = response.json()
            error_obj = error_body.get("error") if isinstance(error_body, dict) else None
            if isinstance(error_obj, dict) and error_obj.get("message"):
                message = str(error_obj["message"])
        except ValueError:
            message = response.text[:200] or message
        logger.warning("Google Places refused query (%s): %s", response.status_code, message)
        raise upstream_error(f"Google Places a refusé la requête : {message}")

    try:
        body = response.json()
    except ValueError as exc:
        raise upstream_error("Réponse Google Places illisible.") from exc
    places = body.get("places") if isinstance(body, dict) else None
    if not isinstance(places, list):
        return []

    normalized = [_normalize_place(place) for place in places if isinstance(place, dict)]
    return [place for place in normalized if place is not None]


async def reverse_geocode(latitude: float, longitude: float) -> list[str]:
    """Return city-name candidates, most precise first (locality, province, region)."""
    key = _require_key()
    params = {
        "latlng": f"{latitude},{longitude}",
        "key": key,
        "language": settings.GOOGLE_MAPS_LANGUAGE,
        "region": settings.GOOGLE_MAPS_REGION,
        "result_type": "locality|administrative_area_level_2|administrative_area_level_1",
    }
    try:
        async with httpx.AsyncClient(timeout=_TIMEOUT) as client:
            response = await client.get(GEOCODING_URL, params=params)
    except httpx.HTTPError as exc:
        logger.warning("Google Geocoding unreachable: %s", exc)
        raise upstream_error("Google Maps est injoignable pour le moment.") from exc

    if response.status_code >= 400:
        raise upstream_error("Google Geocoding a refusé la requête.")

    try:
        body = response.json()
    except ValueError as exc:
        raise upstream_error("Réponse Google Geocoding illisible.") from exc
    if not isinstance(body, dict) or body.get("status") not in ("OK", "ZERO_RESULTS"):
        message = body.get("error_message") if isinstance(body, dict) else None
        status = body.get("status") if isinstance(body, dict) else None
        logger.warning("Google Geocoding error: %s", message or status or "invalid body")
        raise upstream_error("Géocodage indisponible pour le moment.")

    candidates: list[str] = []
    for result in body.get("results") or []:
        for component in result.get("address_components") or []:
            types = component.get("types") or []
            if any(
                kind in types
                for kind in ("locality", "administrative_area_level_2", "administrative_area_level_1")
            ):
                name = component.get("long_name")
                if isinstance(name, str) and name.strip() and name.strip() not in candidates:
                    candidates.append(name.strip())
    return candidates


async def geocode_address(address: str) -> Optional[tuple[float, float]]:
    """Forward geocode a one-off address (used by the city-coordinates script)."""
    key = _require_key()
    params = {
        "address": address,
        "key": key,
        "language": settings.GOOGLE_MAPS_LANGUAGE,
        "region": settings.GOOGLE_MAPS_REGION,
    }
    try:
        async with httpx.AsyncClient(timeout=_TIMEOUT) as client:
            response = await client.get(GEOCODING_URL, params=params)
        if response.status_code >= 400:
            return None
        body = response.json()
        results = body.get("results") if isinstance(body, dict) else None
        if not results:
            return None
        location = results[0].get("geometry", {}).get("location", {})
        latitude = location.get("lat")
        longitude = location.get("lng")
        if isinstance(latitude, (int, float)) and isinstance(longitude, (int, float)):
            return float(latitude), float(longitude)
    except (httpx.HTTPError, ValueError):
        return None
    return None
