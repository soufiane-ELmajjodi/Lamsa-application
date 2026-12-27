import asyncio
import hashlib
import time
from datetime import datetime, timezone
from types import SimpleNamespace

import httpx
import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa
from pydantic import ValidationError

from app.errors import AppError
from app.models import Role, User
from app.schemas.auth import SocialAppleIn, SocialGoogleIn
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
    return asyncio.new_event_loop().run_until_complete(coro)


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


# --------------------------------------------------------------- social_login
class _FakeDb:
    def __init__(self):
        self.added = []
        self.flushed = False
        self.committed = False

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
        "avatar_url": None,
    }
    data.update(overrides)
    return SocialIdentity(**data)


def _stub_session(monkeypatch, existing=None):
    async def lookup(db, email):
        return existing

    async def persist(db, user_id, ip, user_agent):
        return "refresh-token-value"

    monkeypatch.setattr(auth_service, "_user_by_email", lookup)
    monkeypatch.setattr(auth_service, "_persist_refresh_token", persist)


def test_social_login_creates_a_verified_client_account(monkeypatch):
    _stub_session(monkeypatch, existing=None)
    db = _FakeDb()
    result = _run(auth_service.social_login(db, _identity()))
    assert result["user"]["email"] == "salma@example.ma"
    assert result["user"]["fullName"] == "Salma B"
    assert result["user"]["role"] == "CLIENT"
    assert result["user"]["emailVerified"] is True
    assert result["accessToken"]
    assert result["refreshToken"] == "refresh-token-value"
    created = next(obj for obj in db.added if isinstance(obj, User))
    assert created.role == Role.CLIENT
    assert created.emailVerifiedAt is not None
    # The random password can never be used to sign in with a password.
    assert auth_service.verify_password("", created.passwordHash) is False
    assert db.flushed and db.committed


def test_social_login_links_existing_account_and_verifies_email(monkeypatch):
    existing = User(
        id="u-existing",
        fullName="Salma",
        email="salma@example.ma",
        phone=None,
        avatarUrl=None,
        passwordHash="hash",
        role=Role.CLIENT,
        isActive=True,
        emailVerifiedAt=None,
    )
    _stub_session(monkeypatch, existing=existing)
    db = _FakeDb()
    result = _run(auth_service.social_login(db, _identity()))
    assert result["user"]["id"] == "u-existing"
    assert existing.emailVerifiedAt is not None
    assert not any(isinstance(obj, User) for obj in db.added)
    assert db.committed


def test_social_login_rejects_disabled_account(monkeypatch):
    existing = User(
        id="u-disabled",
        fullName="Salma",
        email="salma@example.ma",
        phone=None,
        avatarUrl=None,
        passwordHash="hash",
        role=Role.CLIENT,
        isActive=False,
        emailVerifiedAt=datetime.now(timezone.utc),
    )
    _stub_session(monkeypatch, existing=existing)
    with pytest.raises(AppError) as error:
        _run(auth_service.social_login(_FakeDb(), _identity()))
    assert error.value.status == 401
