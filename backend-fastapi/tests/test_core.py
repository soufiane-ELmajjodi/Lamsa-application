import json
import time
from types import SimpleNamespace

import jwt
import pytest
from sqlalchemy import select

from app.config import settings
from app.errors import AppError
from app.models import Role, Salon
from app.services.visibility import public_salon_conditions
from app.security import (
    AUDIENCE,
    ISSUER,
    generate_refresh_token,
    hash_password,
    hash_token,
    parse_duration_seconds,
    sign_access_token,
    verify_access_token,
    verify_password,
)
from app.timeutil import add_days, day_of_week, format_minutes, instant_at, local_date_iso
from app.services.bookings import allowed_transitions, assert_transition
from app.models import BookingStatus
from app.schemas.auth import RegisterIn


def test_password_hash_roundtrip():
    hashed = hash_password("Motdepasse1")
    assert hashed != "Motdepasse1"
    assert verify_password("Motdepasse1", hashed)
    assert not verify_password("wrong", hashed)
    assert not verify_password("Motdepasse1", "not-a-bcrypt-hash")


def test_registration_requires_business_profile_only_for_owners():
    client = RegisterIn(
        fullName="Yasmine Ait Baha",
        email="yasmine@example.ma",
        password="secure123",
    )
    assert client.businessProfile is None

    owner = RegisterIn(
        fullName="Amine Tazi",
        email="amine@example.ma",
        password="secure123",
        phone="0612345678",
        role="SALON_OWNER",
        businessProfile={
            "name": "Salon Amine",
            "city": "Casablanca",
            "address": "12 rue Anfa",
            "businessCategories": ["barber", "massage"],
            "specialties": ["Taille de barbe", "Massage relaxant"],
        },
    )
    assert owner.businessProfile is not None
    assert owner.businessProfile.businessCategories == ["barber", "massage"]

    with pytest.raises(ValueError):
        RegisterIn(
            fullName="Amine Tazi",
            email="amine@example.ma",
            password="secure123",
            role="SALON_OWNER",
        )


def test_refresh_token_hash_is_peppered_and_stable():
    token = generate_refresh_token()
    digest = hash_token(token)
    assert digest == hash_token(token)
    assert len(digest) == 64
    assert digest != token


def test_access_token_roundtrip_and_wrong_audience():
    user = SimpleNamespace(id="cuid123", email="a@b.ma", role=Role.CLIENT)
    token = sign_access_token(user)
    payload = verify_access_token(token)
    assert payload == {"sub": "cuid123", "email": "a@b.ma", "role": "CLIENT"}

    forged = jwt.encode(
        {"sub": "x", "email": "a@b.ma", "role": "CLIENT", "iss": ISSUER,
         "aud": "other-app", "iat": int(time.time()), "exp": int(time.time()) + 60},
        settings.JWT_ACCESS_SECRET,
        algorithm="HS256",
    )
    with pytest.raises(AppError) as error:
        verify_access_token(forged)
    assert error.value.status == 401


def test_expired_token_is_rejected():
    expired = jwt.encode(
        {"sub": "x", "email": "a@b.ma", "role": "CLIENT", "iss": ISSUER,
         "aud": AUDIENCE, "iat": int(time.time()) - 120, "exp": int(time.time()) - 60},
        settings.JWT_ACCESS_SECRET,
        algorithm="HS256",
    )
    with pytest.raises(AppError):
        verify_access_token(expired)


def test_duration_parsing():
    assert parse_duration_seconds("15m") == 900
    assert parse_duration_seconds("1h") == 3600
    assert parse_duration_seconds("7d") == 604800
    assert parse_duration_seconds("30") == 30


def test_time_helpers():
    assert instant_at("2026-05-04", 540, "Africa/Casablanca").isoformat() == "2026-05-04T08:00:00+00:00"
    assert local_date_iso(instant_at("2026-05-04", 60, "Africa/Casablanca"), "Africa/Casablanca") == "2026-05-04"
    assert day_of_week("2026-05-04") == 1  # Monday
    assert day_of_week("2026-05-03") == 0  # Sunday
    assert add_days("2026-12-31", 1) == "2027-01-01"
    assert format_minutes(1440) == "24:00"


def test_public_salon_visibility_requires_real_approved_salon():
    conditions = public_salon_conditions()
    assert len(conditions) == 2  # approved + real active owner
    assert len(public_salon_conditions(require_active_service=True)) == 3

    sql = str(select(Salon.id).where(*conditions))
    assert "status" in sql
    assert "User" in sql
    assert settings.demo_email_domain

    bookable_sql = str(
        select(Salon.id).where(*public_salon_conditions(require_active_service=True))
    )
    assert "Service" in bookable_sql


def test_status_transitions_matrix():
    assert BookingStatus.CANCELLED in allowed_transitions(BookingStatus.PENDING, Role.CLIENT)
    assert BookingStatus.CONFIRMED not in allowed_transitions(BookingStatus.PENDING, Role.CLIENT)
    assert BookingStatus.CONFIRMED in allowed_transitions(BookingStatus.PENDING, Role.SALON_OWNER)
    assert allowed_transitions(BookingStatus.COMPLETED, Role.SALON_OWNER) == []
    assert_transition(BookingStatus.PENDING, BookingStatus.CANCELLED, Role.CLIENT)
    with pytest.raises(AppError) as error:
        assert_transition(BookingStatus.COMPLETED, BookingStatus.CANCELLED, Role.CLIENT)
    assert error.value.code == "INVALID_STATUS_TRANSITION"


def test_visibility_keeps_phone_only_owners_visible():
    sql = str(select(Salon.id).where(*public_salon_conditions()))
    assert "IS NULL" in sql
