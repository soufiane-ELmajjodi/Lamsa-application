import asyncio
import hashlib
import time
from datetime import datetime, timedelta, timezone
from types import SimpleNamespace

import httpx
import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa
from pydantic import ValidationError

from app.errors import AppError
from app.models import City, Professional, Role, Salon, User
from app.schemas.auth import SocialAppleIn, SocialCompleteIn, SocialGoogleIn
from app.security import sign_access_token, verify_access_token
from app.services import auth as auth_service
from app.services import oauth as oauth_service
from app.services.oauth import SocialIdentity


# --------------------------------------------------------------------- helpers
def _google_transport(claims, status_code=200):
    def handler(request: httpx.Request) -> httpx.Response:
        assert request.url.params["id_token"] == "google-id-token"
        return httpx.Response(status_code, json=claims)

    return httpx.MockTransport(handler)


def _google_claims(**overrides):
    claims = {
        "aud": "ios-client-id",
        "iss": "https://accounts.google.com",
        "sub": "google-123",
        "email": "Salma@Example.MA",
        "email_verified": "true",
        "name": "Salma B",
        "picture": "https://lh3.googleusercontent.com/a/salma",
    }
    claims.update(overrides)
    return claims


def _run(coro):
    loop = asyncio.new_event_loop()
    try:
        return loop.run_until_complete(coro)
    finally:
        loop.close()


def _apple_key():
    return rsa.generate_private_key(public_exponent=65537, key_size=2048)


class _FakeJwkClient:
    def __init__(self, key=None, error=None):
        self._key = key
        self._error = error

    def get_signing_key_from_jwt(self, token):
        if self._error is not None:
            raise self._error
        return SimpleNamespace(key=self._key)


def _apple_token(private_key, raw_nonce="raw-nonce", **overrides):
    payload = {
        "iss": "https://appleid.apple.com",
        "aud": "com.example.flutter_application_1",
        "exp": int(time.time()) + 600,
        "iat": int(time.time()),
        "sub": "apple-123",
        "email": "Salma@Privaterelay.Appleid.com",
        "email_verified": "true",
        "nonce": hashlib.sha256(raw_nonce.encode()).hexdigest(),
    }
    payload.update(overrides)
    return jwt.encode(
        payload,
        private_key,
        algorithm="RS256",
        headers={"kid": "test-key"},
    )


# ---------------------------------------------------------------------- Google
def test_google_token_is_verified_and_normalized():
    identity = _run(
        oauth_service.verify_google_token(
            "google-id-token",
            client_ids=["ios-client-id"],
            transport=_google_transport(_google_claims()),
        )
    )
    assert identity.provider == "google"
    assert identity.subject == "google-123"
    assert identity.email == "salma@example.ma"
    assert identity.name == "Salma B"
    assert identity.avatar_url == "https://lh3.googleusercontent.com/a/salma"


def test_google_token_rejects_wrong_audience_and_unverified_email():
    with pytest.raises(AppError) as wrong_aud:
        _run(
            oauth_service.verify_google_token(
                "google-id-token",
                client_ids=["ios-client-id"],
                transport=_google_transport(_google_claims(aud="other-client")),
            )
        )
    assert wrong_aud.value.status == 401
    assert wrong_aud.value.code == "OAUTH_TOKEN_INVALID"

    with pytest.raises(AppError) as unverified:
        _run(
            oauth_service.verify_google_token(
                "google-id-token",
                client_ids=["ios-client-id"],
                transport=_google_transport(
                    _google_claims(email_verified="false")
                ),
            )
        )
    assert unverified.value.status == 401
    assert unverified.value.code == "OAUTH_EMAIL_UNVERIFIED"


def test_google_token_handles_provider_errors():
    with pytest.raises(AppError) as rejected:
        _run(
            oauth_service.verify_google_token(
                "google-id-token",
                client_ids=["ios-client-id"],
                transport=_google_transport({"error": "invalid_token"}, 400),
            )
        )
    assert rejected.value.status == 401

    def offline(request):
        raise httpx.ConnectError("offline", request=request)

    with pytest.raises(AppError) as unavailable:
        _run(
            oauth_service.verify_google_token(
                "google-id-token",
                client_ids=["ios-client-id"],
                transport=httpx.MockTransport(offline),
            )
        )
    assert unavailable.value.status == 502


def test_unconfigured_providers_return_not_configured(monkeypatch):
    monkeypatch.setattr(oauth_service.settings, "GOOGLE_OAUTH_CLIENT_IDS", "")
    monkeypatch.setattr(oauth_service.settings, "APPLE_OAUTH_CLIENT_IDS", "")
    for coro in (
        oauth_service.verify_google_token("google-id-token"),
        oauth_service.verify_apple_token("apple-identity-token"),
    ):
        with pytest.raises(AppError) as error:
            _run(coro)
        assert error.value.status == 503
        assert error.value.code == "NOT_CONFIGURED"


# ----------------------------------------------------------------------- Apple
def test_apple_token_is_verified_with_nonce_and_name():
    key = _apple_key()
    token = _apple_token(key)
    identity = _run(
        oauth_service.verify_apple_token(
            token,
            nonce="raw-nonce",
            full_name="  Salma   El  ",
            client_ids=["com.example.flutter_application_1"],
            jwk_client=_FakeJwkClient(key.public_key()),
        )
    )
    assert identity.provider == "apple"
    assert identity.subject == "apple-123"
    assert identity.email == "salma@privaterelay.appleid.com"
    assert identity.name == "Salma   El"


def test_apple_token_rejects_bad_nonce_signature_audience_and_expiry():
    key = _apple_key()
    other_key = _apple_key()
    cases = [
        (_apple_token(key), "wrong-raw-nonce", key.public_key()),
        (_apple_token(key), "raw-nonce", other_key.public_key()),
        (_apple_token(key, aud="com.other.app"), "raw-nonce", key.public_key()),
        (_apple_token(key, exp=int(time.time()) - 60), "raw-nonce", key.public_key()),
    ]
    for token, nonce, public_key in cases:
        with pytest.raises(AppError) as error:
            _run(
                oauth_service.verify_apple_token(
                    token,
                    nonce=nonce,
                    client_ids=["com.example.flutter_application_1"],
                    jwk_client=_FakeJwkClient(public_key),
                )
            )
        assert error.value.status == 401
        assert error.value.code == "OAUTH_TOKEN_INVALID"


def test_apple_token_rejects_unverified_email_and_jwks_outage():
    key = _apple_key()
    with pytest.raises(AppError) as unverified:
        _run(
            oauth_service.verify_apple_token(
                _apple_token(key, email_verified="false"),
                nonce="raw-nonce",
                client_ids=["com.example.flutter_application_1"],
                jwk_client=_FakeJwkClient(key.public_key()),
            )
        )
    assert unverified.value.code == "OAUTH_EMAIL_UNVERIFIED"

    with pytest.raises(AppError) as outage:
        _run(
            oauth_service.verify_apple_token(
                _apple_token(key),
                nonce="raw-nonce",
                client_ids=["com.example.flutter_application_1"],
                jwk_client=_FakeJwkClient(
                    error=jwt.PyJWKClientConnectionError("offline")
                ),
            )
        )
    assert outage.value.status == 502


# ------------------------------------------------------------------- payloads
def test_social_payloads_are_validated():
    assert SocialGoogleIn(idToken="  " + "x" * 30 + "  ").idToken == "x" * 30
    with pytest.raises(ValidationError):
        SocialGoogleIn(idToken="short")

    payload = SocialAppleIn(
        identityToken="t" * 40,
        nonce="",
        fullName="  Salma   El  ",
    )
    assert payload.nonce is None
    assert payload.fullName == "Salma El"
    with pytest.raises(ValidationError):
        SocialAppleIn(identityToken="short")


def test_social_complete_payload_asks_only_missing_fields():
    token = "r" * 40
    client = SocialCompleteIn(
        registrationToken=token, role="CLIENT", phone="0612345678"
    )
    assert client.phone == "+212612345678"
    assert client.businessProfile is None

    with pytest.raises(ValidationError):
        SocialCompleteIn(registrationToken=token, role="CLIENT", phone="123")

    business = {
        "name": "Salon Salma",
        "address": "12 rue Anfa",
        "city": "Casablanca",
        "businessCategories": ["barber"],
        "specialties": ["Coupes"],
    }
    pro = SocialCompleteIn(
        registrationToken=token,
        role="SALON_OWNER",
        phone="0612345678",
        businessProfile=business,
    )
    assert pro.businessProfile is not None
    with pytest.raises(ValidationError):
        # A professional account needs its business profile and phone.
        SocialCompleteIn(
            registrationToken=token, role="SALON_OWNER", phone="0612345678"
        )
    with pytest.raises(ValidationError):
        SocialCompleteIn(
            registrationToken=token, role="SALON_OWNER", businessProfile=business
        )
    with pytest.raises(ValidationError):
        # A client account cannot smuggle a business profile.
        SocialCompleteIn(
            registrationToken=token, role="CLIENT", businessProfile=business
        )


# ------------------------------------------------------- registration hand-off
def test_registration_token_round_trip_and_scope():
    identity = _identity(email="salma@example.ma")
    token = oauth_service.issue_registration_token(identity)
    restored = oauth_service.read_registration_token(token)
    assert restored == identity

    # The hand-off token is not an API access token.
    with pytest.raises(AppError):
        verify_access_token(token)

    # An API access token cannot be used as a registration token.
    user = User(
        id="u1",
        fullName="Salma",
        email="salma@example.ma",
        phone=None,
        avatarUrl=None,
        passwordHash="hash",
        role=Role.CLIENT,
    )
    with pytest.raises(AppError):
        oauth_service.read_registration_token(sign_access_token(user))

    with pytest.raises(AppError):
        oauth_service.read_registration_token(token + "tampered")


def test_expired_registration_token_is_rejected():
    now = datetime.now(timezone.utc)
    expired = jwt.encode(
        {
            "purpose": oauth_service.SOCIAL_REGISTRATION_PURPOSE,
            "provider": "google",
            "sub": "g-1",
            "email": "salma@example.ma",
            "iat": now - timedelta(minutes=30),
            "exp": now - timedelta(minutes=15),
        },
        oauth_service.settings.JWT_ACCESS_SECRET,
        algorithm="HS256",
    )
    with pytest.raises(AppError) as error:
        oauth_service.read_registration_token(expired)
    assert error.value.status == 401


# ------------------------------------------------------------------- database
class _FakeDb:
    def __init__(self, scalar_results=None):
        self.scalar_results = list(scalar_results or [])
        self.added = []
        self.flushed = False
        self.committed = False
        self.executed = 0

    async def scalar(self, stmt):
        return self.scalar_results.pop(0) if self.scalar_results else None

    async def execute(self, stmt):
        self.executed += 1

    def add(self, obj):
        self.added.append(obj)

    async def flush(self):
        self.flushed = True

    async def commit(self):
        self.committed = True

    async def refresh(self, obj):
        pass


def _identity(**overrides):
    data = {
        "provider": "google",
        "subject": "google-123",
        "email": "Salma@Example.MA",
        "name": "Salma B",
        "avatar_url": "https://lh3.googleusercontent.com/a/salma",
    }
    data.update(overrides)
    return SocialIdentity(**data)


def _stub_refresh(monkeypatch):
    async def persist(db, user_id, ip, user_agent):
        return "refresh-token-value"

    monkeypatch.setattr(auth_service, "_persist_refresh_token", persist)


def _existing_user(verified=True, active=True):
    return User(
        id="u-existing",
        fullName="Salma",
        email="salma@example.ma",
        phone=None,
        avatarUrl=None,
        passwordHash="hash",
        role=Role.CLIENT,
        isActive=active,
        emailVerifiedAt=(
            datetime.now(timezone.utc) if verified else None
        ),
    )


# ----------------------------------------------------------------- social_start
def test_social_start_signs_in_existing_verified_account(monkeypatch):
    _stub_refresh(monkeypatch)
    existing = _existing_user()
    db = _FakeDb([existing])
    result = _run(auth_service.social_start(db, _identity()))
    assert result["user"]["id"] == "u-existing"
    assert result["user"]["emailVerified"] is True
    assert result["accessToken"]
    assert result["refreshToken"] == "refresh-token-value"
    assert "registrationRequired" not in result
    assert db.committed


def test_social_start_never_links_unverified_or_disabled_accounts(monkeypatch):
    _stub_refresh(monkeypatch)
    with pytest.raises(AppError) as unverified:
        _run(
            auth_service.social_start(
                _FakeDb([_existing_user(verified=False)]), _identity()
            )
        )
    assert unverified.value.status == 409
    assert "non vérifié" in unverified.value.message

    with pytest.raises(AppError) as disabled:
        _run(
            auth_service.social_start(
                _FakeDb([_existing_user(active=False)]), _identity()
            )
        )
    assert disabled.value.status == 401


def test_social_start_asks_only_for_missing_profile_on_new_identity():
    db = _FakeDb()
    result = _run(auth_service.social_start(db, _identity()))
    assert result["registrationRequired"] is True
    assert "accessToken" not in result
    assert result["profile"] == {
        "provider": "google",
        "email": "salma@example.ma",
        "fullName": "Salma B",
        "avatarUrl": "https://lh3.googleusercontent.com/a/salma",
    }
    identity = oauth_service.read_registration_token(result["registrationToken"])
    assert identity.email == "salma@example.ma"
    assert not any(isinstance(obj, User) for obj in db.added)


# ---------------------------------------------------------------- social_complete
def _business_profile():
    return {
        "name": "Salon Salma",
        "address": "12 rue Anfa",
        "city": "Casablanca",
        "businessCategories": ["barber"],
        "specialties": ["Coupes"],
        "description": None,
        "coverImage": None,
        "latitude": None,
        "longitude": None,
    }


def test_social_complete_creates_verified_client_without_otp(monkeypatch):
    _stub_refresh(monkeypatch)

    async def otp_must_not_be_sent(*args, **kwargs):
        raise AssertionError("no OTP for a provider-verified e-mail")

    monkeypatch.setattr(auth_service, "_send_verification_code", otp_must_not_be_sent)
    db = _FakeDb()
    result = _run(
        auth_service.social_complete(
            db,
            _identity(name=None),
            role="CLIENT",
            phone="+212612345678",
        )
    )
    assert result["user"]["email"] == "salma@example.ma"
    # Without a provider name, the e-mail local part is used.
    assert result["user"]["fullName"] == "Salma"
    assert result["user"]["role"] == "CLIENT"
    assert result["user"]["emailVerified"] is True
    assert result["user"]["phone"] == "+212612345678"
    assert result["accessToken"]
    assert result["refreshToken"] == "refresh-token-value"
    created = next(obj for obj in db.added if isinstance(obj, User))
    assert created.emailVerifiedAt is not None
    assert created.avatarUrl == "https://lh3.googleusercontent.com/a/salma"
    # The generated password can never be used to sign in with a password.
    assert auth_service.verify_password("", created.passwordHash) is False
    assert db.flushed and db.committed


def test_social_complete_creates_professional_salon(monkeypatch):
    _stub_refresh(monkeypatch)
    db = _FakeDb()
    result = _run(
        auth_service.social_complete(
            db,
            _identity(),
            role="SALON_OWNER",
            phone="+212612345678",
            business_profile=_business_profile(),
        )
    )
    assert result["user"]["role"] == "SALON_OWNER"
    assert result["user"]["emailVerified"] is True
    assert result["accessToken"]
    added_types = {type(obj) for obj in db.added}
    assert User in added_types
    assert City in added_types
    assert Salon in added_types
    assert Professional in added_types


def test_social_complete_never_links_duplicate_phone(monkeypatch):
    _stub_refresh(monkeypatch)
    other = User(
        id="u-phone",
        fullName="Other",
        email="other@example.ma",
        phone="+212612345678",
        avatarUrl=None,
        passwordHash="hash",
        role=Role.CLIENT,
        isActive=True,
        emailVerifiedAt=datetime.now(timezone.utc),
    )
    db = _FakeDb([None, other])
    with pytest.raises(AppError) as conflict:
        _run(
            auth_service.social_complete(
                db,
                _identity(),
                role="CLIENT",
                phone="+212612345678",
            )
        )
    assert conflict.value.status == 409
    assert "téléphone" in conflict.value.message
    assert not any(isinstance(obj, User) for obj in db.added)


def test_social_complete_double_submit_signs_in_instead_of_duplicating(monkeypatch):
    _stub_refresh(monkeypatch)
    existing = _existing_user()
    db = _FakeDb([existing])
    result = _run(
        auth_service.social_complete(
            db, _identity(), role="CLIENT", phone="+212612345678"
        )
    )
    assert result["user"]["id"] == "u-existing"
    assert result["accessToken"]
    assert not any(isinstance(obj, User) for obj in db.added)


def test_classic_registration_still_sends_the_otp(monkeypatch):
    # Independent from the developer's .env (which may disable OTP locally).
    monkeypatch.setattr(
        auth_service.settings, "AUTH_REQUIRE_EMAIL_VERIFICATION", True
    )
    sent = []

    async def send_code(db, user, channel, enforce_cooldown=True):
        sent.append((user.email, channel))
        return 60

    monkeypatch.setattr(auth_service, "_send_verification_code", send_code)
    db = _FakeDb()
    result = _run(
        auth_service.register(
            db,
            full_name="Salma",
            email="classic@example.ma",
            password="Password1",
            phone=None,
            role="CLIENT",
        )
    )
    assert result["verificationRequired"] is True
    assert "accessToken" not in result
    assert sent == [("classic@example.ma", "EMAIL")]
    created = next(obj for obj in db.added if isinstance(obj, User))
    assert created.emailVerifiedAt is None
