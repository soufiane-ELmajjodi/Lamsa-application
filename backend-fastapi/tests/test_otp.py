import re
from datetime import datetime, timezone

import pytest
from pydantic import ValidationError

from app.models import Role, User
from app.schemas.auth import ResetPasswordIn, VerifyEmailIn
from app.services.auth import public_user
from app.services.otp import generate_code


def test_otp_codes_are_always_six_digits():
    codes = {generate_code() for _ in range(200)}
    assert all(re.fullmatch(r"\d{6}", code) for code in codes)
    assert len(codes) > 150  # random, not a fixed value


def test_verify_email_payload_requires_six_digits():
    payload = VerifyEmailIn(email="  Test@Example.MA ", code=" 123456 ")
    assert payload.email == "test@example.ma"
    assert payload.code == "123456"

    with pytest.raises(ValidationError):
        VerifyEmailIn(email="test@example.ma", code="12345")
    with pytest.raises(ValidationError):
        VerifyEmailIn(email="not-an-email", code="123456")


def test_reset_password_payload_validates_password():
    payload = ResetPasswordIn(
        email="test@example.ma", code="654321", newPassword="Nouveau123"
    )
    assert payload.code == "654321"

    with pytest.raises(ValidationError):
        ResetPasswordIn(
            email="test@example.ma", code="654321", newPassword="court"
        )


def test_public_user_exposes_verification_state():
    user = User(
        id="u1",
        fullName="Salma",
        email="salma@example.ma",
        phone=None,
        avatarUrl=None,
        passwordHash="hash",
        role=Role.CLIENT,
        emailVerifiedAt=datetime.now(timezone.utc),
    )
    assert public_user(user)["emailVerified"] is True
    user.emailVerifiedAt = None
    assert public_user(user)["emailVerified"] is False


def test_phone_registration_requires_phone_and_verifies_via_otp_payload():
    from app.schemas.auth import RegisterIn, VerifyOtpIn

    payload = RegisterIn(
        fullName="Salma",
        password="Password1",
        phone="0612345678",
        verificationChannel="PHONE",
    )
    assert payload.phone == "+212612345678"
    assert payload.email is None

    with pytest.raises(ValidationError):
        RegisterIn(
            fullName="Salma",
            password="Password1",
            verificationChannel="PHONE",
        )

    otp_payload = VerifyOtpIn(
        identifier="0612345678", channel="PHONE", code="123456"
    )
    assert otp_payload.identifier == "+212612345678"


def test_login_accepts_a_phone_identifier():
    from app.schemas.auth import LoginIn

    payload = LoginIn(identifier="0612345678", password="Password1")
    assert payload.identifier == "+212612345678"
    assert payload.email is None


def test_public_user_exposes_phone_verification():
    user = User(
        id="u2",
        fullName="Yassine",
        email=None,
        phone="+212612345678",
        avatarUrl=None,
        passwordHash="hash",
        role=Role.CLIENT,
        phoneVerifiedAt=datetime.now(timezone.utc),
    )
    data = public_user(user)
    assert data["email"] is None
    assert data["phoneVerified"] is True
    assert data["emailVerified"] is False


def test_password_over_72_bytes_is_rejected_not_a_500():
    with pytest.raises(ValidationError):
        ResetPasswordIn(
            email="test@example.ma",
            code="654321",
            newPassword="a" * 72 + "1",
        )


def test_open_exception_hours_must_be_ordered():
    from app.schemas.hours import ExceptionIn

    with pytest.raises(ValidationError):
        ExceptionIn(
            date="2026-05-04",
            isClosed=False,
            opensAtMinutes=1200,
            closesAtMinutes=600,
        )
