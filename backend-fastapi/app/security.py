from __future__ import annotations

import hashlib
import hmac
import re
import secrets
from datetime import datetime, timedelta, timezone
from typing import Any, Optional

import jwt

from .config import settings
from .errors import unauthorized

ISSUER = "lhla9-api"
AUDIENCE = "lhla9-app"
ALGORITHM = "HS256"

_DURATION_RE = re.compile(r"^\s*(\d+)\s*(s|m|h|d|w)?\s*$", re.IGNORECASE)
_UNITS = {
    "s": 1,
    "m": 60,
    "h": 60 * 60,
    "d": 24 * 60 * 60,
    "w": 7 * 24 * 60 * 60,
}


def parse_duration_seconds(value: str) -> int:
    """'15m', '1h', '7d', '30' (seconds) → seconds. Mirrors jsonwebtoken."""
    match = _DURATION_RE.match(str(value))
    if not match:
        raise ValueError(f"Invalid duration: {value!r}")
    amount = int(match.group(1))
    unit = (match.group(2) or "s").lower()
    return amount * _UNITS[unit]


def sign_access_token(user: Any) -> str:
    now = datetime.now(timezone.utc)
    role = user.role.value if hasattr(user.role, "value") else str(user.role)
    payload = {
        "email": user.email,
        "role": role,
        "sub": user.id,
        "iss": ISSUER,
        "aud": AUDIENCE,
        "iat": now,
        "exp": now + timedelta(seconds=parse_duration_seconds(settings.JWT_ACCESS_TTL)),
    }
    return jwt.encode(payload, settings.JWT_ACCESS_SECRET, algorithm=ALGORITHM)


def verify_access_token(token: str) -> dict[str, Any]:
    try:
        decoded = jwt.decode(
            token,
            settings.JWT_ACCESS_SECRET,
            algorithms=[ALGORITHM],
            issuer=ISSUER,
            audience=AUDIENCE,
            options={"require": ["sub", "exp", "iat"]},
        )
    except jwt.PyJWTError as exc:
        raise unauthorized("Session expirée, merci de vous reconnecter.") from exc
    if not decoded.get("sub"):
        raise unauthorized("Session expirée, merci de vous reconnecter.")
    return {
        "sub": str(decoded["sub"]),
        "email": str(decoded.get("email", "")),
        "role": str(decoded.get("role", "")),
    }


def generate_refresh_token() -> str:
    return secrets.token_urlsafe(48)


def hash_token(token: str) -> str:
    return hmac.new(
        settings.TOKEN_PEPPER.encode("utf-8"),
        token.encode("utf-8"),
        hashlib.sha256,
    ).hexdigest()


def refresh_token_expiry(frm: Optional[datetime] = None) -> datetime:
    base = frm or datetime.now(timezone.utc)
    return base + timedelta(days=settings.JWT_REFRESH_TTL_DAYS)


def generate_password_reset_token() -> str:
    return secrets.token_urlsafe(32)


def password_reset_expiry(frm: Optional[datetime] = None) -> datetime:
    base = frm or datetime.now(timezone.utc)
    return base + timedelta(hours=1)


def hash_password(password: str) -> str:
    import bcrypt

    return bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt(rounds=12)).decode("utf-8")


def verify_password(password: str, password_hash: str) -> bool:
    import bcrypt

    try:
        return bcrypt.checkpw(password.encode("utf-8"), password_hash.encode("utf-8"))
    except ValueError:
        return False
