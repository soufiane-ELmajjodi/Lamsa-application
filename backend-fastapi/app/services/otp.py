"""Six-digit email OTP codes, stored hashed with a pepper.

Codes are single-use, short-lived, rate-limited and attempt-limited. Only the
HMAC digest is persisted, exactly like refresh tokens.
"""

from __future__ import annotations

import hmac
import secrets
from datetime import datetime, timedelta, timezone
from typing import Optional

from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession

from ..config import settings
from ..errors import otp_cooldown, unauthorized
from ..ids import cuid
from ..models import EmailOtp, User
from ..security import hash_token

PURPOSE_VERIFY_EMAIL = "EMAIL_VERIFICATION"
PURPOSE_VERIFY_PHONE = "PHONE_VERIFICATION"
PURPOSE_RESET_PASSWORD = "PASSWORD_RESET"


def generate_code() -> str:
    return f"{secrets.randbelow(1_000_000):06d}"


def _now() -> datetime:
    return datetime.now(timezone.utc)


async def _latest(
    db: AsyncSession, user_id: str, purpose: str
) -> Optional[EmailOtp]:
    return await db.scalar(
        select(EmailOtp)
        .where(EmailOtp.userId == user_id, EmailOtp.purpose == purpose)
        .order_by(EmailOtp.createdAt.desc())
        .limit(1)
    )


async def issue_code(
    db: AsyncSession,
    user: User,
    purpose: str,
    *,
    enforce_cooldown: bool = True,
) -> tuple[str, int]:
    """Create and return ``(code, resend_after_seconds)``.

    The caller commits the surrounding transaction after sending the e-mail.
    Previous active codes for the same purpose are invalidated.
    """
    now = _now()
    latest = await _latest(db, user.id, purpose)
    if enforce_cooldown and latest is not None:
        elapsed = (now - latest.createdAt).total_seconds()
        if elapsed < settings.AUTH_OTP_RESEND_SECONDS:
            remaining = max(
                1, int(settings.AUTH_OTP_RESEND_SECONDS - elapsed + 0.999)
            )
            raise otp_cooldown(
                "Un code vient déjà d’être envoyé. Patientez avant de réessayer.",
                {"retryAfterSeconds": remaining},
            )

    await db.execute(
        update(EmailOtp)
        .where(
            EmailOtp.userId == user.id,
            EmailOtp.purpose == purpose,
            EmailOtp.consumedAt.is_(None),
        )
        .values(consumedAt=now)
    )

    code = generate_code()
    db.add(
        EmailOtp(
            id=cuid(),
            userId=user.id,
            purpose=purpose,
            codeHash=hash_token(code),
            expiresAt=now + timedelta(minutes=settings.AUTH_OTP_TTL_MINUTES),
        )
    )
    return code, settings.AUTH_OTP_RESEND_SECONDS


async def verify_code(
    db: AsyncSession,
    user: User,
    purpose: str,
    code: str,
) -> EmailOtp:
    """Return the matching active OTP or raise a public 401.

    A wrong code increments the attempt counter and commits it, so the limit
    survives the request/rollback cycle.
    """
    now = _now()
    row = await db.scalar(
        select(EmailOtp)
        .where(
            EmailOtp.userId == user.id,
            EmailOtp.purpose == purpose,
            EmailOtp.consumedAt.is_(None),
        )
        .order_by(EmailOtp.createdAt.desc())
        .limit(1)
        # Row lock: concurrent verification / attempt increments serialize, so
        # one code cannot be redeemed twice and parallel guesses cannot skip
        # the attempt counter.
        .with_for_update()
    )
    invalid = unauthorized("Code invalide ou expiré.")
    if row is None or row.expiresAt <= now:
        raise invalid
    if row.attempts >= settings.AUTH_OTP_MAX_ATTEMPTS:
        raise invalid

    if not hmac.compare_digest(row.codeHash, hash_token(code.strip())):
        row.attempts += 1
        await db.commit()
        raise invalid

    return row


def mark_consumed(row: EmailOtp) -> None:
    row.consumedAt = _now()
