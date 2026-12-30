import asyncio
import logging
import re
from datetime import datetime, timedelta, timezone

import httpx
import pytest
from pydantic import ValidationError

from app.config import Settings, settings
from app.errors import AppError
from app.models import EmailOtp, Role, User
from app.schemas.auth import ResetPasswordIn, VerifyEmailIn
from app.security import hash_token
from app.services import auth as auth_service
from app.services import email as email_service
from app.services import otp, whatsapp as whatsapp_service
from app.services.auth import public_user
from app.services.otp import generate_code


def _run(coro):
    loop = asyncio.new_event_loop()
    try:
        return loop.run_until_complete(coro)
    finally:
        loop.close()


class _FakeDb:
    def __init__(self, scalar_result=None, scalar_results=None):
        if scalar_results is not None:
            self.scalar_results = list(scalar_results)
        elif scalar_result is not None:
            self.scalar_results = [scalar_result]
        else:
            self.scalar_results = []
        self.added = []
        self.executed = 0
        self.committed = 0

    async def scalar(self, stmt):
        return self.scalar_results.pop(0) if self.scalar_results else None

    async def execute(self, stmt):
        self.executed += 1

    async def flush(self):
        pass

    async def commit(self):
        self.committed += 1

    async def rollback(self):
        pass

    async def refresh(self, obj):
        pass

    def add(self, obj):
        self.added.append(obj)


def _user(**overrides):
    data = {
        "id": "u-otp",
        "fullName": "Salma",
        "email": "salma@example.ma",
        "phone": None,
        "avatarUrl": None,
        "passwordHash": "hash",
        "role": Role.CLIENT,
        "isActive": True,
        "emailVerifiedAt": None,
        "phoneVerifiedAt": None,
        "createdAt": datetime.now(timezone.utc),
    }
    data.update(overrides)
    return User(**data)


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


# ---------------------------------------------------------------- OTP storage
def test_otp_default_ttl_is_five_minutes_and_codes_are_hashed(monkeypatch):
    assert Settings.model_fields["AUTH_OTP_TTL_MINUTES"].default == 5
    monkeypatch.setattr(settings, "AUTH_OTP_TTL_MINUTES", 5)
    db = _FakeDb()
    before = datetime.now(timezone.utc)
    code, resend_after = _run(
        otp.issue_code(
            db, _user(), otp.PURPOSE_VERIFY_EMAIL, enforce_cooldown=False
        )
    )
    assert re.fullmatch(r"\d{6}", code)
    assert resend_after == settings.AUTH_OTP_RESEND_SECONDS
    row = next(obj for obj in db.added if isinstance(obj, EmailOtp))
    # Only the peppered HMAC digest is stored, never the plain code.
    assert row.codeHash != code
    assert row.codeHash == hash_token(code)
    delta = (row.expiresAt - before).total_seconds()
    assert 4 * 60 + 50 <= delta <= 5 * 60 + 10
    # Previously active codes of the same purpose are invalidated.
    assert db.executed == 1


def test_otp_resend_cooldown_is_enforced():
    latest = EmailOtp(
        id="o1",
        userId="u-otp",
        purpose=otp.PURPOSE_VERIFY_EMAIL,
        codeHash=hash_token("111111"),
        expiresAt=datetime.now(timezone.utc) + timedelta(minutes=5),
        createdAt=datetime.now(timezone.utc),
        attempts=0,
    )
    with pytest.raises(AppError) as error:
        _run(
            otp.issue_code(
                _FakeDb(scalar_result=latest),
                _user(),
                otp.PURPOSE_VERIFY_EMAIL,
            )
        )
    assert error.value.status == 429
    assert error.value.code == "OTP_COOLDOWN"
    assert error.value.details["retryAfterSeconds"] > 0


def test_verify_code_checks_expiry_attempts_and_hash():
    now = datetime.now(timezone.utc)
    user = _user()
    valid = EmailOtp(
        id="o1",
        userId="u-otp",
        purpose=otp.PURPOSE_VERIFY_EMAIL,
        codeHash=hash_token("123456"),
        expiresAt=now + timedelta(minutes=5),
        attempts=0,
    )
    assert _run(otp.verify_code(_FakeDb(scalar_result=valid), user,
                               otp.PURPOSE_VERIFY_EMAIL, "123456")) is valid

    wrong = EmailOtp(
        id="o2",
        userId="u-otp",
        purpose=otp.PURPOSE_VERIFY_EMAIL,
        codeHash=hash_token("123456"),
        expiresAt=now + timedelta(minutes=5),
        attempts=0,
    )
    db = _FakeDb(scalar_result=wrong)
    with pytest.raises(AppError) as invalid:
        _run(otp.verify_code(db, user, otp.PURPOSE_VERIFY_EMAIL, "000000"))
    assert invalid.value.status == 401
    assert wrong.attempts == 1
    assert db.committed == 1

    locked = EmailOtp(
        id="o3",
        userId="u-otp",
        purpose=otp.PURPOSE_VERIFY_EMAIL,
        codeHash=hash_token("123456"),
        expiresAt=now + timedelta(minutes=5),
        attempts=settings.AUTH_OTP_MAX_ATTEMPTS,
    )
    with pytest.raises(AppError):
        _run(
            otp.verify_code(
                _FakeDb(scalar_result=locked),
                user,
                otp.PURPOSE_VERIFY_EMAIL,
                "123456",
            )
        )

    expired = EmailOtp(
        id="o4",
        userId="u-otp",
        purpose=otp.PURPOSE_VERIFY_EMAIL,
        codeHash=hash_token("123456"),
        expiresAt=now - timedelta(seconds=1),
        attempts=0,
    )
    with pytest.raises(AppError):
        _run(
            otp.verify_code(
                _FakeDb(scalar_result=expired),
                user,
                otp.PURPOSE_VERIFY_EMAIL,
                "123456",
            )
        )


def test_verify_email_activates_the_account_and_returns_a_session():
    now = datetime.now(timezone.utc)
    user = _user()
    row = EmailOtp(
        id="o1",
        userId="u-otp",
        purpose=otp.PURPOSE_VERIFY_EMAIL,
        codeHash=hash_token("123456"),
        expiresAt=now + timedelta(minutes=5),
        attempts=0,
    )
    db = _FakeDb(scalar_results=[user, row])
    result = _run(auth_service.verify_email(db, "salma@example.ma", "123456"))
    assert result["user"]["emailVerified"] is True
    assert result["accessToken"]
    assert result["refreshToken"]
    assert user.emailVerifiedAt is not None
    assert row.consumedAt is not None
    assert db.committed == 1


def test_verify_whatsapp_otp_activates_the_phone_account():
    now = datetime.now(timezone.utc)
    user = _user(
        email=None,
        phone="+212612345678",
    )
    row = EmailOtp(
        id="o2",
        userId="u-otp",
        purpose=otp.PURPOSE_VERIFY_PHONE,
        codeHash=hash_token("654321"),
        expiresAt=now + timedelta(minutes=5),
        attempts=0,
    )
    db = _FakeDb(scalar_results=[user, row])
    result = _run(
        auth_service.verify_otp(
            db, identifier="+212612345678", channel="PHONE", code="654321"
        )
    )
    assert result["user"]["phoneVerified"] is True
    assert user.phoneVerifiedAt is not None
    assert result["accessToken"]


def test_login_is_blocked_until_the_account_is_verified(monkeypatch):
    monkeypatch.setattr(settings, "AUTH_OTP_TTL_MINUTES", 5)
    monkeypatch.setattr(auth_service, "verify_password", lambda pw, h: True)
    sent = []

    async def fake_send(db, user, channel, enforce_cooldown=True):
        sent.append((channel, user.email, user.phone))
        return 60

    monkeypatch.setattr(auth_service, "_send_verification_code", fake_send)

    email_user = _user()
    db = _FakeDb(scalar_result=email_user)
    with pytest.raises(AppError) as blocked:
        _run(auth_service.login(db, "salma@example.ma", "Password1"))
    assert blocked.value.status == 403
    assert blocked.value.code == "EMAIL_NOT_VERIFIED"
    assert blocked.value.details["channel"] == "EMAIL"
    assert blocked.value.details["identifier"] == "salma@example.ma"
    assert blocked.value.details["expiresInMinutes"] == 5
    assert sent == [("EMAIL", "salma@example.ma", None)]

    phone_user = _user(email=None, phone="+212612345678")
    db = _FakeDb(scalar_result=phone_user)
    with pytest.raises(AppError) as blocked_phone:
        _run(auth_service.login(db, "+212612345678", "Password1"))
    assert blocked_phone.value.code == "EMAIL_NOT_VERIFIED"
    assert blocked_phone.value.details["channel"] == "PHONE"
    assert blocked_phone.value.details["identifier"] == "+212612345678"
    assert sent[-1] == ("PHONE", None, "+212612345678")


# ---------------------------------------------------------------------- Resend
def test_resend_email_payload_and_dev_fallback(monkeypatch, caplog):
    monkeypatch.setattr(settings, "RESEND_API_KEY", "re_test_key")
    monkeypatch.setattr(settings, "EMAIL_FROM", "Lamsa <onboarding@resend.dev>")
    monkeypatch.setattr(settings, "RESEND_API_BASE_URL", "https://api.resend.com")
    captured = {}

    async def fake_post(url, payload, headers, transport=None):
        captured.update(url=url, payload=payload, headers=headers)
        return httpx.Response(200, json={"id": "email-1"})

    monkeypatch.setattr(email_service, "_post_email", fake_post)
    _run(
        email_service.send_otp_email(
            "salma@example.ma", "123456", otp.PURPOSE_VERIFY_EMAIL, 5
        )
    )
    assert captured["url"] == "https://api.resend.com/emails"
    assert captured["headers"]["Authorization"] == "Bearer re_test_key"
    assert captured["payload"]["to"] == ["salma@example.ma"]
    assert captured["payload"]["from"] == "Lamsa <onboarding@resend.dev>"
    assert "123456" in captured["payload"]["text"]
    assert "5 minutes" in captured["payload"]["text"]
    assert "123456" in captured["payload"]["html"]

    # Test mode without provider: the code is only logged, no HTTP call.
    monkeypatch.setattr(settings, "RESEND_API_KEY", "")
    monkeypatch.setattr(settings, "AUTH_OTP_DEV_LOG_CODES", True)
    monkeypatch.setattr(settings, "NODE_ENV", "development")
    with caplog.at_level(logging.WARNING, logger="lhla9.email"):
        _run(
            email_service.send_otp_email(
                "salma@example.ma", "654321", otp.PURPOSE_VERIFY_EMAIL, 5
            )
        )
    assert any("654321" in r.getMessage() for r in caplog.records)

    monkeypatch.setattr(settings, "AUTH_OTP_DEV_LOG_CODES", False)
    with pytest.raises(AppError) as not_configured:
        _run(
            email_service.send_otp_email(
                "salma@example.ma", "654321", otp.PURPOSE_VERIFY_EMAIL, 5
            )
        )
    assert not_configured.value.status == 503


def test_resend_refusal_is_reported(monkeypatch):
    monkeypatch.setattr(settings, "RESEND_API_KEY", "re_test_key")

    async def refuse(url, payload, headers, transport=None):
        return httpx.Response(422, json={"message": "Invalid from address"})

    monkeypatch.setattr(email_service, "_post_email", refuse)
    with pytest.raises(AppError) as error:
        _run(
            email_service.send_otp_email(
                "salma@example.ma", "123456", otp.PURPOSE_VERIFY_EMAIL, 5
            )
        )
    assert error.value.status == 502
    assert "Invalid from address" in error.value.message


# ------------------------------------------------------------- WhatsApp Cloud API
def _configure_cloud(monkeypatch, template="lamsa_otp"):
    for key, value in {
        "WHATSAPP_CLOUD_ACCESS_TOKEN": "cloud-token",
        "WHATSAPP_CLOUD_PHONE_NUMBER_ID": "123456789",
        "WHATSAPP_CLOUD_TEMPLATE_NAME": template,
        "WHATSAPP_CLOUD_TEMPLATE_LANGUAGE": "fr",
        "WHATSAPP_CLOUD_API_VERSION": "v23.0",
        "WHATSAPP_CLOUD_API_BASE_URL": "https://graph.facebook.com",
        "TWILIO_ACCOUNT_SID": "",
        "TWILIO_AUTH_TOKEN": "",
        "TWILIO_WHATSAPP_FROM": "",
        "AUTH_OTP_DEV_LOG_CODES": False,
    }.items():
        monkeypatch.setattr(settings, key, value)


def test_whatsapp_cloud_api_uses_approved_template(monkeypatch):
    _configure_cloud(monkeypatch)
    captured = {}

    async def fake_post(url, **kwargs):
        captured.update(url=url, **kwargs)
        return httpx.Response(200, json={"messages": [{"id": "wamid.1"}]})

    monkeypatch.setattr(whatsapp_service, "_post", fake_post)
    _run(
        whatsapp_service.send_otp_whatsapp(
            "+212612345678", "123456", otp.PURPOSE_VERIFY_PHONE, 5
        )
    )
    assert captured["url"] == "https://graph.facebook.com/v23.0/123456789/messages"
    assert captured["headers"]["Authorization"] == "Bearer cloud-token"
    payload = captured["json_body"]
    assert payload["messaging_product"] == "whatsapp"
    assert payload["to"] == "212612345678"
    assert payload["type"] == "template"
    template = payload["template"]
    assert template["name"] == "lamsa_otp"
    assert template["language"] == {"code": "fr"}
    assert template["components"] == [
        {
            "type": "body",
            "parameters": [{"type": "text", "text": "123456"}],
        }
    ]


def test_whatsapp_cloud_api_text_fallback_without_template(monkeypatch):
    _configure_cloud(monkeypatch, template="")
    captured = {}

    async def fake_post(url, **kwargs):
        captured.update(url=url, **kwargs)
        return httpx.Response(200, json={"messages": [{"id": "wamid.2"}]})

    monkeypatch.setattr(whatsapp_service, "_post", fake_post)
    _run(
        whatsapp_service.send_otp_whatsapp(
            "+212612345678", "123456", otp.PURPOSE_VERIFY_PHONE, 5
        )
    )
    payload = captured["json_body"]
    assert payload["type"] == "text"
    assert "123456" in payload["text"]["body"]
    assert "5 minutes" in payload["text"]["body"]


def test_whatsapp_cloud_api_errors(monkeypatch):
    _configure_cloud(monkeypatch)

    async def refuse(url, **kwargs):
        return httpx.Response(
            400,
            json={"error": {"message": "Template name does not exist", "code": 132001}},
        )

    monkeypatch.setattr(whatsapp_service, "_post", refuse)
    with pytest.raises(AppError) as refused:
        _run(
            whatsapp_service.send_otp_whatsapp(
                "+212612345678", "123456", otp.PURPOSE_VERIFY_PHONE, 5
            )
        )
    assert refused.value.status == 502
    assert "Template name does not exist" in refused.value.message

    async def offline(url, **kwargs):
        raise httpx.ConnectError("offline")

    monkeypatch.setattr(whatsapp_service, "_post", offline)
    with pytest.raises(AppError) as unreachable:
        _run(
            whatsapp_service.send_otp_whatsapp(
                "+212612345678", "123456", otp.PURPOSE_VERIFY_PHONE, 5
            )
        )
    assert unreachable.value.status == 502


def test_whatsapp_falls_back_to_twilio_and_dev_log(monkeypatch, caplog):
    _configure_cloud(monkeypatch, template="")
    monkeypatch.setattr(settings, "WHATSAPP_CLOUD_ACCESS_TOKEN", "")
    monkeypatch.setattr(settings, "WHATSAPP_CLOUD_PHONE_NUMBER_ID", "")
    monkeypatch.setattr(settings, "TWILIO_ACCOUNT_SID", "AC123")
    monkeypatch.setattr(settings, "TWILIO_AUTH_TOKEN", "twilio-token")
    monkeypatch.setattr(settings, "TWILIO_WHATSAPP_FROM", "whatsapp:+14155238886")
    monkeypatch.setattr(settings, "TWILIO_WHATSAPP_CONTENT_SID", "HX123")
    captured = {}

    async def fake_post(url, **kwargs):
        captured.update(url=url, **kwargs)
        return httpx.Response(201, json={"sid": "SM1"})

    monkeypatch.setattr(whatsapp_service, "_post", fake_post)
    _run(
        whatsapp_service.send_otp_whatsapp(
            "+212612345678", "123456", otp.PURPOSE_VERIFY_PHONE, 5
        )
    )
    assert captured["url"].endswith("/2010-04-01/Accounts/AC123/Messages.json")
    assert captured["data"]["To"] == "whatsapp:+212612345678"
    assert captured["data"]["ContentSid"] == "HX123"
    assert captured["auth"] == ("AC123", "twilio-token")

    # No provider: local test mode only logs the code (never in production).
    monkeypatch.setattr(settings, "TWILIO_ACCOUNT_SID", "")
    monkeypatch.setattr(settings, "AUTH_OTP_DEV_LOG_CODES", True)
    monkeypatch.setattr(settings, "NODE_ENV", "development")
    with caplog.at_level(logging.WARNING, logger="lhla9.whatsapp"):
        _run(
            whatsapp_service.send_otp_whatsapp(
                "+212612345678", "987654", otp.PURPOSE_VERIFY_PHONE, 5
            )
        )
    assert any("987654" in r.getMessage() for r in caplog.records)

    monkeypatch.setattr(settings, "AUTH_OTP_DEV_LOG_CODES", False)
    with pytest.raises(AppError) as not_configured:
        _run(
            whatsapp_service.send_otp_whatsapp(
                "+212612345678", "987654", otp.PURPOSE_VERIFY_PHONE, 5
            )
        )
    assert not_configured.value.status == 503
