from __future__ import annotations

from typing import Optional

from fastapi import APIRouter, Depends, Request, Response
from sqlalchemy.ext.asyncio import AsyncSession

from ..db import get_db
from ..deps import get_current_user
from ..models import User
from ..schemas.auth import (
    ForgotPasswordIn,
    LoginIn,
    RefreshIn,
    RegisterIn,
    ResendOtpIn,
    ResendVerificationIn,
    ResetPasswordIn,
    SocialAppleIn,
    SocialCompleteIn,
    SocialGoogleIn,
    VerifyEmailIn,
    VerifyOtpIn,
)
from ..services import auth as auth_service
from ..services import oauth as oauth_service
from ..utils import data_response

router = APIRouter(prefix="/auth", tags=["Auth"])


def _meta(request: Request) -> tuple[Optional[str], Optional[str]]:
    ip = request.client.host if request.client else None
    return ip, request.headers.get("user-agent")


@router.post("/register", status_code=201)
async def register(
    payload: RegisterIn,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> dict:
    ip, user_agent = _meta(request)
    result = await auth_service.register(
        db,
        full_name=payload.fullName,
        email=str(payload.email) if payload.email else None,
        password=payload.password,
        phone=payload.phone,
        role=payload.role,
        channel=payload.verificationChannel,
        business_profile=(
            payload.businessProfile.model_dump()
            if payload.businessProfile is not None
            else None
        ),
        plan_code=payload.planCode,
        ip=ip,
        user_agent=user_agent,
    )
    return data_response(result)


@router.post("/login")
async def login(
    payload: LoginIn,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> dict:
    ip, user_agent = _meta(request)
    result = await auth_service.login(
        db,
        identifier=payload.identifier or str(payload.email),
        password=payload.password,
        ip=ip,
        user_agent=user_agent,
    )
    return data_response(result)


@router.post("/social/google")
async def social_google(
    payload: SocialGoogleIn,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> dict:
    ip, user_agent = _meta(request)
    identity = await oauth_service.verify_google_token(payload.idToken)
    return data_response(
        await auth_service.social_start(
            db, identity, ip=ip, user_agent=user_agent
        )
    )


@router.post("/social/apple")
async def social_apple(
    payload: SocialAppleIn,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> dict:
    ip, user_agent = _meta(request)
    identity = await oauth_service.verify_apple_token(
        payload.identityToken,
        nonce=payload.nonce,
        full_name=payload.fullName,
    )
    return data_response(
        await auth_service.social_start(
            db, identity, ip=ip, user_agent=user_agent
        )
    )


@router.post("/social/complete")
async def social_complete(
    payload: SocialCompleteIn,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> dict:
    ip, user_agent = _meta(request)
    identity = oauth_service.read_registration_token(payload.registrationToken)
    return data_response(
        await auth_service.social_complete(
            db,
            identity,
            role=payload.role,
            phone=payload.phone,
            business_profile=(
                payload.businessProfile.model_dump()
                if payload.businessProfile is not None
                else None
            ),
            ip=ip,
            user_agent=user_agent,
        )
    )


@router.post("/refresh")
async def refresh(
    payload: RefreshIn,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> dict:
    ip, user_agent = _meta(request)
    result = await auth_service.refresh_session(
        db, payload.refreshToken, ip=ip, user_agent=user_agent
    )
    return data_response(result)


@router.post("/logout", status_code=204)
async def logout(
    payload: RefreshIn,
    db: AsyncSession = Depends(get_db),
) -> Response:
    # Possessing the refresh token is the credential: revoking it must work
    # even when the short-lived access token has already expired.
    await auth_service.logout(db, payload.refreshToken)
    return Response(status_code=204)


@router.get("/me")
async def me(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await auth_service.get_me(db, user.id))


@router.post("/verify-email")
async def verify_email(
    payload: VerifyEmailIn,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> dict:
    ip, user_agent = _meta(request)
    return data_response(
        await auth_service.verify_email(
            db,
            email=str(payload.email),
            code=payload.code,
            ip=ip,
            user_agent=user_agent,
        )
    )


@router.post("/verify-otp")
async def verify_otp(
    payload: VerifyOtpIn,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> dict:
    ip, user_agent = _meta(request)
    return data_response(
        await auth_service.verify_otp(
            db,
            identifier=payload.identifier,
            channel=payload.channel,
            code=payload.code,
            ip=ip,
            user_agent=user_agent,
        )
    )


@router.post("/resend-otp")
async def resend_otp(
    payload: ResendOtpIn,
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await auth_service.resend_otp(
            db,
            identifier=payload.identifier,
            channel=payload.channel,
        )
    )


@router.post("/resend-verification")
async def resend_verification(
    payload: ResendVerificationIn,
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await auth_service.resend_verification(db, str(payload.email))
    )


@router.post("/forgot-password")
async def forgot_password(
    payload: ForgotPasswordIn,
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await auth_service.forgot_password(db, str(payload.email)))


@router.post("/reset-password")
async def reset_password(
    payload: ResetPasswordIn,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> dict:
    ip, user_agent = _meta(request)
    return data_response(
        await auth_service.reset_password(
            db,
            email=str(payload.email),
            code=payload.code,
            new_password=payload.newPassword,
            ip=ip,
            user_agent=user_agent,
        )
    )
