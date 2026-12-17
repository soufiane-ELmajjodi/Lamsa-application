import pytest
from pydantic import ValidationError

from app.models import Audience
from app.schemas.admin import AdminDiscoveryImportIn
from app.services import discovery
from app.services.google_places import _normalize_place


def test_discovery_categories_match_home_sections():
    assert set(discovery.DISCOVERY_CATEGORIES) == {
        "barber-men",
        "hair-women",
        "massage",
    }
    barbers = discovery.DISCOVERY_CATEGORIES["barber-men"]
    assert barbers["audience"] == Audience.MEN
    assert barbers["businessCategory"] == "barber"
    assert discovery.DISCOVERY_CATEGORIES["hair-women"]["audience"] == Audience.WOMEN
    assert discovery.DISCOVERY_CATEGORIES["massage"]["audience"] == Audience.ALL


def test_places_normalization_extracts_discovery_fields():
    place = {
        "id": "places/ChIJabc123",
        "displayName": {"text": "Barbier Atlas", "languageCode": "fr"},
        "formattedAddress": "12 rue Test, Casablanca, Maroc",
        "location": {"latitude": 33.58, "longitude": -7.63},
        "rating": 4.6,
        "userRatingCount": 123,
        "googleMapsUri": "https://maps.google.com/?cid=1",
        "businessStatus": "OPERATIONAL",
        "addressComponents": [
            {
                "longText": "Maarif",
                "shortText": "Maarif",
                "types": ["sublocality_level_1", "sublocality"],
            }
        ],
        "nationalPhoneNumber": "+212 522-00-00-00",
    }

    normalized = _normalize_place(place)

    assert normalized is not None
    assert normalized["placeId"] == "ChIJabc123"
    assert normalized["name"] == "Barbier Atlas"
    assert normalized["district"] == "Maarif"
    assert normalized["rating"] == 4.6
    assert normalized["ratingCount"] == 123
    assert normalized["latitude"] == 33.58
    assert normalized["businessStatus"] == "OPERATIONAL"


def test_places_normalization_ignores_incomplete_results():
    assert _normalize_place({"id": "places/x"}) is None
    assert _normalize_place({"displayName": {"text": "Sans identifiant"}}) is None


def test_admin_import_payload_defaults_and_validation():
    payload = AdminDiscoveryImportIn(city="  Casablanca  ")
    assert payload.city == "Casablanca"
    assert payload.categories == []
    assert payload.limitPerCategory == 10
    assert payload.autoApprove is None

    with pytest.raises(ValidationError):
        AdminDiscoveryImportIn(city="Casablanca", categories=["unknown"])

    with pytest.raises(ValidationError):
        AdminDiscoveryImportIn(city="C", limitPerCategory=0)
