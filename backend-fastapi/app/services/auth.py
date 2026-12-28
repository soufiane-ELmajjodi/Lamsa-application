from __future__ import annotations

import asyncio
import secrets
from datetime import datetime, timezone
from typing import Optional

from sqlalchemy import func, or_, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from ..config import settings
from ..errors import (
    AppError,
    conflict,
    email_not_verified,
    not_configured,
    unauthorized,
)
from ..ids import cuid
from ..models import (
    City,
    Professional,
    RefreshToken,
    Salon,
    SalonStatus,
    User,
)
from ..security import (
    generate_refresh_token,
    hash_password,
    hash_token,
    refresh_token_expiry,
    sign_access_token,
    verify_access_token,
    verify_password,
)
from ..utils import iso, unique_slug
from . import email as email_service
from . import otp
from . import whatsapp as whatsapp_service
from .oauth import SocialIdentity, issue_registration_token
from ..verification import is_user_verified

# Business slugs collected by the sign-up form → staff title on the public page.
_BUSINESS_TITLES = {
    "barber": "Barber / Barbier",
    "hairdresser": "Coiffeur / Coiffeuse",
    "beauty": "Salon de beauté / Esthétique",
    "massage": "Massage & Bien-être",
    "spa": "Spa & Hammam",
    "facial": "Soins du visage",
    "nails": "Manucure & Pédicure",
    "lashes_brows": "Beauté du regard",
    "body": "Soins du corps",
}


def public_user(user: User) -> dict:
    return {
        "id": user.id,
        "fullName": user.fullName,
        "email": user.email,
        "phone": user.phone,
        "avatarUrl": user.avatarUrl,
        "role": user.role.value if hasattr(user.role, "value") else str(user.role),
        "emailVerified": user.emailVerifiedAt is not None,
        "phoneVerified": user.phoneVerifiedAt is not None,
        "createdAt": iso(user.createdAt),
    }


def _issue_access(user: User) -> str:
    return sign_access_token(user)


async def _persist_refresh_token(
    db: AsyncSession,
    user_id: str,
    ip: Optional[str],
    user_agent: Optional[str],
) -> str:
    token = generate_refresh_token()
    db.add(
        RefreshToken(
            id=cuid(),
            userId=user_id,
            tokenHash=hash_token(token),
            expiresAt=refresh_token_expiry(),
            createdByIp=ip,
            userAgent=(user_agent or "")[:255] or None,
        )
    )
    return token


def _auth_result(user: User, refresh_token: str) -> dict:
    return {
        "user": public_user(user),
        "accessToken": _issue_access(user),
        "refreshToken": refresh_token,
        "accessTokenExpiresIn": settings.JWT_ACCESS_TTL,
    }


def _verification_details(
    user: User,
    channel: str,
    resend_after: Optional[int] = None,
) -> dict:
    identifier = user.phone if channel == "PHONE" else user.email
    return {
        "channel": channel,
        "identifier": identifier,
        "email": user.email,
        "phone": user.phone,
        "resendAfterSeconds": resend_after,
        "expiresInMinutes": settings.AUTH_OTP_TTL_MINUTES,
    }


async def _send_verification_code(
    db: AsyncSession,
    user: User,
    channel: str,
    *,
    enforce_cooldown: bool = True,
) -> int:
    purpose = (
        otp.PURPOSE_VERIFY_PHONE
        if channel == "PHONE"
        else otp.PURPOSE_VERIFY_EMAIL
    )
    code, resend_after = await otp.issue_code(
        db,
        user,
        purpose,
        enforce_cooldown=enforce_cooldown,
    )
    if channel == "PHONE":
        if not user.phone:
            raise unauthorized("Numéro de téléphone manquant.")
        await whatsapp_service.send_otp_whatsapp(
            user.phone,
            code,
            purpose,
            settings.AUTH_OTP_TTL_MINUTES,
        )
    else:
        if not user.email:
            raise unauthorized("Adresse e-mail manquante.")
        await email_service.send_otp_email(
            user.email,
            code,
            purpose,
            settings.AUTH_OTP_TTL_MINUTES,
        )
    return resend_after


async def register(
    db: AsyncSession,
    full_name: str,
    email: Optional[str],
    password: str,
    phone: Optional[str],
    role: str,
    channel: str = "EMAIL",
    business_profile: Optional[dict] = None,
    plan_code: Optional[str] = None,
    ip: Optional[str] = None,
    user_agent: Optional[str] = None,
    avatar_url: Optional[str] = None,
    email_preverified: bool = False,
) -> dict:
    email = email.strip().lower() if email else None
    discovery_email = settings.DISCOVERY_OWNER_EMAIL.strip().lower()
    if email and (
        (
            settings.demo_email_domain
            and email.endswith(f"@{settings.demo_email_domain}")
        )
        or (discovery_email and email == discovery_email)
    ):
        raise conflict("Cette adresse e-mail est réservée.")

    conditions = []
    if email:
        conditions.append(func.lower(User.email) == email)
    if phone:
        conditions.append(User.phone == phone)
    existing = (
        await db.scalar(select(User).where(or_(*conditions)))
        if conditions
        else None
    )
    if existing is not None:
        same_email = bool(email) and (existing.email or "").lower() == email
        raise conflict(
            "Un compte existe déjà avec cet e-mail."
            if same_email
            else "Un compte existe déjà avec ce numéro de téléphone."
        )

    password_hash = await asyncio.to_thread(hash_password, password)

    user = User(
        id=cuid(),
        fullName=full_name,
        email=email,
        phone=phone,
        avatarUrl=avatar_url,
        passwordHash=password_hash,
        role=role,
    )
    db.add(user)
    await db.flush()

    if business_profile is not None:
        city_name = business_profile["city"].strip()
        city = await db.scalar(
            select(City).where(func.lower(City.name) == city_name.lower())
        )
        if city is None:
            city = City(
                id=cuid(),
                name=city_name,
                slug=await unique_slug(db, City, city_name),
            )
            db.add(city)
            await db.flush()

        duplicate_listing = await db.scalar(
            select(Salon.id).where(
                func.lower(Salon.name) == business_profile["name"].lower(),
                func.lower(Salon.address) == business_profile["address"].lower(),
                Salon.cityId == city.id,
            )
        )
        if duplicate_listing is not None:
            raise conflict("Un salon avec ce nom et cette adresse existe déjà.")

        salon = Salon(
            id=cuid(),
            ownerId=user.id,
            name=business_profile["name"],
            slug=await unique_slug(db, Salon, business_profile["name"]),
            description=business_profile.get("description"),
            address=business_profile["address"],
            cityId=city.id,
            phone=phone,
            coverImage=business_profile.get("coverImage"),
            latitude=business_profile.get("latitude"),
            longitude=business_profile.get("longitude"),
            businessCategories=business_profile["businessCategories"],
            specialties=business_profile["specialties"],
            # Published after the owner verifies their e-mail or phone.
            status=SalonStatus.PENDING,
        )
        db.add(salon)

        # The owner is the salon's first professional, so the new account shows
        # up in the public "Top professionnels" list right away.
        categories = business_profile["businessCategories"]
        db.add(
            Professional(
                id=cuid(),
                salonId=salon.id,
                userId=user.id,
                displayName=full_name,
                title=_BUSINESS_TITLES.get(
                    categories[0] if categories else "", "Professionnel"
                ),
                isActive=True,
            )
        )

    # Google / Apple already proved the e-mail address: skip the OTP step.
    if email_preverified or not settings.AUTH_REQUIRE_EMAIL_VERIFICATION:
        now = datetime.now(timezone.utc)
        if channel == "PHONE":
            user.phoneVerifiedAt = now
        else:
            user.emailVerifiedAt = now
        if settings.AUTO_APPROVE_NEW_SALONS:
            await db.execute(
                update(Salon)
                .where(Salon.ownerId == user.id, Salon.status == SalonStatus.PENDING)
                .values(status=SalonStatus.APPROVED)
            )
        refresh = await _persist_refresh_token(db, user.id, ip, user_agent)
        await db.commit()
        await db.refresh(user)
        return _auth_result(user, refresh)

    try:
        resend_after = await _send_verification_code(
            db, user, channel, enforce_cooldown=False
        )
    except Exception:
        # No account without a delivered code: roll back the whole sign-up.
        await db.rollback()
        raise

    await db.commit()
    await db.refresh(user)
    return {
        "user": public_user(user),
        "verificationRequired": True,
        **_verification_details(user, channel, resend_after),
    }


async def login(
    db: AsyncSession,
    identifier: str,
    password: str,
    ip: Optional[str] = None,
    user_agent: Optional[str] = None,
) -> dict:
    raw = identifier.strip()
    is_email = "@" in raw
    normalized = raw.lower() if is_email else raw
    clause = (
        func.lower(User.email) == normalized
        if is_email
        else User.phone == normalized
    )
    user = await db.scalar(select(User).where(clause))
    generic_failure = unauthorized("E-mail, téléphone ou mot de passe incorrect.")
    if user is None:
        # Burn a real bcrypt round (valid cost-12 hash) so response time does
        # not reveal account existence.
        await asyncio.to_thread(
            verify_password,
            password,
            "$2b$12$pL5hoEGxdyTAEfZQePKAre2RUu/DcEUG2FoILsVLYpQc4/AKWQBQC",
        )
        raise generic_failure

    valid = await asyncio.to_thread(verify_password, password, user.passwordHash)
    if not valid:
        raise generic_failure
    if not user.isActive:
        raise unauthorized("Ce compte est désactivé.")

    if settings.AUTH_REQUIRE_EMAIL_VERIFICATION and not is_user_verified(user):
        channel = "EMAIL" if is_email else "PHONE"
        resend_after: Optional[int] = None
        try:
            resend_after = await _send_verification_code(db, user, channel)
            await db.commit()
        except AppError as error:
            await db.rollback()
            if error.code != "OTP_COOLDOWN":
                raise
            # rollback expires the ORM instance; refresh before reading it.
            await db.refresh(user)
            resend_after = int(
                (error.details or {}).get(
                    "retryAfterSeconds", settings.AUTH_OTP_RESEND_SECONDS
                )
            )
        raise email_not_verified(
            "Vérifiez votre compte avant de vous connecter. "
            "Un code vous a été envoyé.",
            _verification_details(user, channel, resend_after),
        )

    refresh = await _persist_refresh_token(db, user.id, ip, user_agent)
    await db.commit()
    return _auth_result(user, refresh)


async def _user_by_email(db: AsyncSession, email: str) -> Optional[User]:
    return await db.scalar(select(User).where(func.lower(User.email) == email))


def _social_display_name(identity: SocialIdentity) -> str:
    name = (identity.name or "").strip()
    if len(name) >= 2:
        return name[:120]
    local = identity.email.split("@")[0].strip()
    return (local or "Membre Lamsa")[:120]


async def _social_session_for_user(
    db: AsyncSession,
    user: User,
    identity: SocialIdentity,
    ip: Optional[str],
    user_agent: Optional[str],
) -> dict:
    if not user.isActive:
        raise unauthorized("Ce compte est désactivé.")
    if user.emailVerifiedAt is None:
        raise conflict(
            "Un compte non vérifié existe déjà avec cet e-mail. "
            "Connectez-vous ou terminez sa vérification."
        )
    if not user.avatarUrl and identity.avatar_url:
        user.avatarUrl = identity.avatar_url
    refresh = await _persist_refresh_token(db, user.id, ip, user_agent)
    await db.commit()
    await db.refresh(user)
    return _auth_result(user, refresh)


async def social_existing_account(
    db: AsyncSession,
    identity: SocialIdentity,
    ip: Optional[str] = None,
    user_agent: Optional[str] = None,
) -> Optional[dict]:
    """Returns a session for an existing account matched by verified e-mail.

    Accounts are matched by e-mail only (never by phone, which the provider
    does not verify). An existing account whose e-mail was never verified is
    never silently linked or promoted: that would hand its password to the
    social sign-in. Returns None when no account uses this e-mail yet.
    """
    email = identity.email.strip().lower()
    user = await _user_by_email(db, email)
    if user is None:
        return None
    return await _social_session_for_user(db, user, identity, ip, user_agent)


async def social_start(
    db: AsyncSession,
    identity: SocialIdentity,
    ip: Optional[str] = None,
    user_agent: Optional[str] = None,
) -> dict:
    """Signs in an existing account, or asks only for the missing profile.

    A new identity gets a short-lived registration token carrying the
    provider-verified e-mail/name; no account exists until the completion step.
    """
    session = await social_existing_account(
        db, identity, ip=ip, user_agent=user_agent
    )
    if session is not None:
        return session
    email = identity.email.strip().lower()
    return {
        "registrationRequired": True,
        "registrationToken": issue_registration_token(identity),
        "profile": {
            "provider": identity.provider,
            "email": email,
            "fullName": _social_display_name(identity),
            "avatarUrl": identity.avatar_url,
        },
    }


async def social_complete(
    db: AsyncSession,
    identity: SocialIdentity,
    *,
    role: str,
    phone: Optional[str] = None,
    business_profile: Optional[dict] = None,
    ip: Optional[str] = None,
    user_agent: Optional[str] = None,
) -> dict:
    """Creates the account after the provider-verified completion step.

    Reuses the classic registration rules (reserved e-mails, duplicate e-mail
    and phone checks, salon creation) but skips the OTP because the provider
    already verified the address, and returns the normal Lamsa session.
    """
    email = identity.email.strip().lower()
    existing = await _user_by_email(db, email)
    if existing is not None:
        # Double submission / concurrent request: sign in the account instead
        # of creating a duplicate.
        return await _social_session_for_user(
            db, existing, identity, ip, user_agent
        )
    return await register(
        db,
        full_name=_social_display_name(identity),
        email=email,
        password=secrets.token_urlsafe(24),
        phone=phone,
        role=role,
        channel="EMAIL",
        business_profile=business_profile,
        plan_code=None,
        ip=ip,
        user_agent=user_agent,
        avatar_url=identity.avatar_url,
        email_preverified=True,
    )


async def refresh_session(
    db: AsyncSession,
    presented_token: str,
    ip: Optional[str] = None,
    user_agent: Optional[str] = None,
) -> dict:
    token_hash = hash_token(presented_token)
    row = (
        await db.execute(
            select(RefreshToken, User)
            .join(User, User.id == RefreshToken.userId)
            .where(RefreshToken.tokenHash == token_hash)
            # Serialize concurrent rotations of the same token: the second
            # request waits, then sees revokedAt set and triggers reuse
            # detection instead of minting a second valid session.
            .with_for_update(of=RefreshToken)
        )
    ).first()

    if row is None:
        raise unauthorized("Session invalide, merci de vous reconnecter.")

    stored, user = row
    now = datetime.now(timezone.utc)

    if stored.revokedAt is not None:
        # Reuse of a rotated token: revoke the whole session family.
        await db.execute(
            update(RefreshToken)
            .where(RefreshToken.userId == stored.userId, RefreshToken.revokedAt.is_(None))
            .values(revokedAt=now)
        )
        await db.commit()
        raise unauthorized("Session invalide, merci de vous reconnecter.")

    if stored.expiresAt <= now:
        raise unauthorized("Session expirée, merci de vous reconnecter.")
    if not user.isActive:
        raise unauthorized("Ce compte est désactivé.")
    if settings.AUTH_REQUIRE_EMAIL_VERIFICATION and not is_user_verified(user):
        await db.execute(
            update(RefreshToken)
            .where(
                RefreshToken.userId == stored.userId,
                RefreshToken.revokedAt.is_(None),
            )
            .values(revokedAt=now)
        )
        await db.commit()
        raise email_not_verified(
            "Vérifiez votre compte avant de continuer.",
            _verification_details(
                user, "EMAIL" if user.email else "PHONE"
            ),
        )

    next_token = generate_refresh_token()
    created = RefreshToken(
        id=cuid(),
        userId=stored.userId,
        tokenHash=hash_token(next_token),
        expiresAt=refresh_token_expiry(),
        createdByIp=ip,
        userAgent=(user_agent or "")[:255] or None,
    )
    db.add(created)
    await db.flush()
    stored.revokedAt = now
    stored.replacedByTokenId = created.id
    await db.commit()

    return _auth_result(user, next_token)


async def _user_for_identifier(
    db: AsyncSession, channel: str, identifier: str
) -> Optional[User]:
    value = identifier.strip()
    if channel == "PHONE":
        return await db.scalar(select(User).where(User.phone == value))
    return await db.scalar(
        select(User).where(func.lower(User.email) == value.lower())
    )


async def verify_otp(
    db: AsyncSession,
    identifier: str,
    channel: str,
    code: str,
    ip: Optional[str] = None,
    user_agent: Optional[str] = None,
) -> dict:
    user = await _user_for_identifier(db, channel, identifier)
    # Same generic answer for unknown / inactive / already-verified accounts
    # (no account enumeration through error messages).
    if user is None or not user.isActive:
        raise unauthorized("Code invalide ou expiré.")

    already_verified = (
        user.phoneVerifiedAt is not None
        if channel == "PHONE"
        else user.emailVerifiedAt is not None
    )
    if already_verified:
        raise unauthorized("Code invalide ou expiré.")

    purpose = (
        otp.PURPOSE_VERIFY_PHONE
        if channel == "PHONE"
        else otp.PURPOSE_VERIFY_EMAIL
    )
    row = await otp.verify_code(db, user, purpose, code)
    now = datetime.now(timezone.utc)
    if channel == "PHONE":
        user.phoneVerifiedAt = now
    else:
        user.emailVerifiedAt = now
    otp.mark_consumed(row)

    if settings.AUTO_APPROVE_NEW_SALONS:
        await db.execute(
            update(Salon)
            .where(Salon.ownerId == user.id, Salon.status == SalonStatus.PENDING)
            .values(status=SalonStatus.APPROVED)
        )

    refresh = await _persist_refresh_token(db, user.id, ip, user_agent)
    await db.commit()
    await db.refresh(user)
    return _auth_result(user, refresh)


async def verify_email(
    db: AsyncSession,
    email: str,
    code: str,
    ip: Optional[str] = None,
    user_agent: Optional[str] = None,
) -> dict:
    return await verify_otp(
        db,
        identifier=email,
        channel="EMAIL",
        code=code,
        ip=ip,
        user_agent=user_agent,
    )


async def resend_otp(
    db: AsyncSession, identifier: str, channel: str
) -> dict:
    user = await _user_for_identifier(db, channel, identifier)
    # Identical response shape and values for unknown, inactive, already
    # verified and known accounts (no account enumeration).
    generic_response = {
        "delivered": True,
        "resendAfterSeconds": settings.AUTH_OTP_RESEND_SECONDS,
        "expiresInMinutes": settings.AUTH_OTP_TTL_MINUTES,
    }
    if user is None or not user.isActive:
        return generic_response

    already_verified = (
        user.phoneVerifiedAt is not None
        if channel == "PHONE"
        else user.emailVerifiedAt is not None
    )
    if already_verified:
        return generic_response

    try:
        resend_after = await _send_verification_code(db, user, channel)
        await db.commit()
    except AppError as error:
        await db.rollback()
        if error.code != "OTP_COOLDOWN":
            raise
        resend_after = int(
            (error.details or {}).get(
                "retryAfterSeconds", settings.AUTH_OTP_RESEND_SECONDS
            )
        )
    return {
        "delivered": True,
        "resendAfterSeconds": resend_after,
        "expiresInMinutes": settings.AUTH_OTP_TTL_MINUTES,
    }


async def resend_verification(db: AsyncSession, email: str) -> dict:
    return await resend_otp(db, identifier=email, channel="EMAIL")


async def logout(db: AsyncSession, presented_token: str) -> None:
    await db.execute(
        update(RefreshToken)
        .where(RefreshToken.tokenHash == hash_token(presented_token), RefreshToken.revokedAt.is_(None))
        .values(revokedAt=datetime.now(timezone.utc))
    )
    await db.commit()


async def get_me(db: AsyncSession, user_id: str) -> dict:
    user = await db.scalar(select(User).where(User.id == user_id))
    if user is None:
        raise unauthorized("Compte introuvable.")
    return public_user(user)


async def forgot_password(db: AsyncSession, email: str) -> dict:
    # Check configuration before the account lookup so unknown and known
    # addresses get the same 503. The dev-log fallback (no provider, non-prod)
    # stays available through send_otp_email.
    dev_log_available = (
        settings.AUTH_OTP_DEV_LOG_CODES and not settings.is_production
    )
    if not settings.RESEND_API_KEY.strip() and not dev_log_available:
        raise not_configured(
            "L’envoi d’e-mails n’est pas configuré. Ajoutez RESEND_API_KEY "
            "dans backend-fastapi/.env."
        )

    generic_response = {
        "delivered": True,
        "resendAfterSeconds": settings.AUTH_OTP_RESEND_SECONDS,
        "expiresInMinutes": settings.AUTH_OTP_TTL_MINUTES,
    }
    user = await db.scalar(
        select(User).where(func.lower(User.email) == email.strip().lower())
    )
    if user is None or not user.isActive:
        # Same answer for unknown addresses (no account enumeration).
        return generic_response

    try:
        code, resend_after = await otp.issue_code(
            db, user, otp.PURPOSE_RESET_PASSWORD
        )
        await email_service.send_otp_email(
            user.email,
            code,
            otp.PURPOSE_RESET_PASSWORD,
            settings.AUTH_OTP_TTL_MINUTES,
        )
        await db.commit()
    except AppError as error:
        await db.rollback()
        if error.code != "OTP_COOLDOWN":
            raise
        resend_after = int(
            (error.details or {}).get(
                "retryAfterSeconds", settings.AUTH_OTP_RESEND_SECONDS
            )
        )
    return {
        "delivered": True,
        "resendAfterSeconds": resend_after,
        "expiresInMinutes": settings.AUTH_OTP_TTL_MINUTES,
    }


async def reset_password(
    db: AsyncSession,
    email: str,
    code: str,
    new_password: str,
    ip: Optional[str] = None,
    user_agent: Optional[str] = None,
) -> dict:
    user = await db.scalar(
        select(User).where(func.lower(User.email) == email.strip().lower())
    )
    if user is None or not user.isActive:
        raise unauthorized("Code invalide ou expiré.")

    row = await otp.verify_code(db, user, otp.PURPOSE_RESET_PASSWORD, code)
    now = datetime.now(timezone.utc)
    user.passwordHash = await asyncio.to_thread(hash_password, new_password)
    if user.emailVerifiedAt is None:
        user.emailVerifiedAt = now
        if settings.AUTO_APPROVE_NEW_SALONS:
            await db.execute(
                update(Salon)
                .where(
                    Salon.ownerId == user.id,
                    Salon.status == SalonStatus.PENDING,
                )
                .values(status=SalonStatus.APPROVED)
            )
    otp.mark_consumed(row)
    await db.execute(
        update(RefreshToken)
        .where(RefreshToken.userId == user.id, RefreshToken.revokedAt.is_(None))
        .values(revokedAt=now)
    )
    refresh = await _persist_refresh_token(db, user.id, ip, user_agent)
    await db.commit()
    await db.refresh(user)
    return _auth_result(user, refresh)
