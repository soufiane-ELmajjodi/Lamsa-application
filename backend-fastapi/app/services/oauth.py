"""Google / Apple sign-in token verification.

The app sends the ID token issued by the provider's native sheet; this module
checks it with the provider (signature, issuer, audience, expiry) before the
auth service opens a Lamsa account or session. Each provider stays disabled
until its client IDs are configured (GOOGLE_OAUTH_CLIENT_IDS /
APPLE_OAUTH_CLIENT_IDS).
"""

from __future__ import annotations

import asyncio
import hashlib
import hmac
from dataclasses import dataclass
from typing import Any, Optional

import httpx
import jwt

from ..config import settings
from ..errors import AppError, not_configured

GOOGLE_TOKENINFO_URL = "https://oauth2.googleapis.com/tokeninfo"
GOOGLE_ISSUERS = {"https://accounts.google.com", "accounts.google.com"}
APPLE_ISSUER = "https://appleid.apple.com"
APPLE_JWKS_URL = "https://appleid.apple.com/auth/keys"


@dataclass(frozen=True)
class SocialIdentity:
    """Identity asserted by a verified Google / Apple ID token."""

    provider: str
    subject: str
    email: str
    name: Optional[str]
    avatar_url: Optional[str]


def _invalid(provider: str) -> AppError:
    return AppError(
        401,
        "OAUTH_TOKEN_INVALID",
        f"Jeton {provider} invalide ou expiré.",
    )


def _upstream(provider: str) -> AppError:
    return AppError(
        502,
        "UPSTREAM_ERROR",
        f"{provider} est temporairement indisponible.",
    )


async def verify_google_token(
    id_token: str,
    *,
    client_ids: Optional[list[str]] = None,
    transport: Optional[httpx.AsyncBaseTransport] = None,
) -> SocialIdentity:
    """Validates a Google ID token with Google's tokeninfo endpoint."""
    allowed = settings.google_oauth_client_ids if client_ids is None else client_ids
    if not allowed:
        raise not_configured("La connexion Google n’est pas encore configurée.")
    try:
        async with httpx.AsyncClient(timeout=8.0, transport=transport) as client:
            response = await client.get(
                GOOGLE_TOKENINFO_URL, params={"id_token": id_token}
            )
    except httpx.HTTPError:
        raise _upstream("Google")
    if response.status_code != 200:
        raise _invalid("Google")
    try:
        claims: dict[str, Any] = response.json()
    except ValueError:
        raise _invalid("Google")
    if claims.get("aud") not in allowed or claims.get("iss") not in GOOGLE_ISSUERS:
        raise _invalid("Google")
    if claims.get("email_verified") not in (True, "true", "True"):
        raise AppError(
            401,
            "OAUTH_EMAIL_UNVERIFIED",
            "Adresse e-mail Google non vérifiée.",
        )
    email = str(claims.get("email") or "").strip().lower()
    subject = str(claims.get("sub") or "").strip()
    if not email or not subject or "@" not in email:
        raise _invalid("Google")
    name = str(claims.get("name") or "").strip() or None
    picture = str(claims.get("picture") or "").strip()
    return SocialIdentity(
        provider="google",
        subject=subject,
        email=email,
        name=name[:120] if name else None,
        avatar_url=picture if picture.startswith("https://") else None,
    )


def _decode_apple_token(
    identity_token: str,
    *,
    client_ids: list[str],
    nonce: Optional[str],
    jwk_client: Any,
) -> dict[str, Any]:
    try:
        signing_key = jwk_client.get_signing_key_from_jwt(identity_token)
    except jwt.PyJWKClientConnectionError:
        raise _upstream("Apple")
    except jwt.PyJWKClientError:
        raise _invalid("Apple")
    try:
        claims: dict[str, Any] = jwt.decode(
            identity_token,
            signing_key.key,
            algorithms=["RS256"],
            audience=client_ids,
            issuer=APPLE_ISSUER,
            options={"require": ["sub", "aud", "iss", "exp"]},
        )
    except jwt.PyJWTError:
        raise _invalid("Apple")
    if nonce:
        expected = hashlib.sha256(nonce.encode("utf-8")).hexdigest()
        if not hmac.compare_digest(str(claims.get("nonce") or ""), expected):
            raise _invalid("Apple")
    return claims


async def verify_apple_token(
    identity_token: str,
    *,
    nonce: Optional[str] = None,
    full_name: Optional[str] = None,
    client_ids: Optional[list[str]] = None,
    jwk_client: Any = None,
) -> SocialIdentity:
    """Validates an Apple identity token against Apple's public JWKS."""
    allowed = settings.apple_oauth_client_ids if client_ids is None else client_ids
    if not allowed:
        raise not_configured("La connexion Apple n’est pas encore configurée.")
    if jwk_client is None:
        jwk_client = jwt.PyJWKClient(
            APPLE_JWKS_URL, cache_keys=True, lifespan=3600, timeout=8
        )
    claims = await asyncio.to_thread(
        _decode_apple_token,
        identity_token,
        client_ids=allowed,
        nonce=nonce,
        jwk_client=jwk_client,
    )
    if claims.get("email_verified") not in (True, "true", "True"):
        raise AppError(
            401,
            "OAUTH_EMAIL_UNVERIFIED",
            "Adresse e-mail Apple non vérifiée.",
        )
    email = str(claims.get("email") or "").strip().lower()
    subject = str(claims.get("sub") or "").strip()
    if not email or not subject or "@" not in email:
        raise _invalid("Apple")
    token_name = str(claims.get("name") or "").strip()
    name = (full_name or "").strip() or token_name or None
    return SocialIdentity(
        provider="apple",
        subject=subject,
        email=email,
        name=name[:120] if name else None,
        avatar_url=None,
    )
