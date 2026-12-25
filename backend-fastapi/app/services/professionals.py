from __future__ import annotations

from typing import Optional

from sqlalchemy import delete, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..errors import conflict, not_found
from ..ids import cuid
from ..models import (
    AvailabilityException,
    Professional,
    ProfessionalService,
    Review,
    Role,
    Salon,
    Service,
    User,
)
from ..schemas.hours import ProfessionalExceptionIn
from ..services.hours import exception_json
from ..services.professional_ratings import professional_rank_key, professional_rating_json
from ..services.salons import assert_salon_access
from .visibility import public_salon_conditions
from ..timeutil import parse_iso_date
from ..utils import iso, money


def professional_json(row: Professional, include_services: bool = False) -> dict:
    payload = {
        "id": row.id,
        "salonId": row.salonId,
        "userId": row.userId,
        "displayName": row.displayName,
        "title": row.title,
        "bio": row.bio,
        "avatarUrl": row.avatarUrl,
        "isActive": row.isActive,
        **professional_rating_json(row),
        "createdAt": iso(row.createdAt),
        "updatedAt": iso(row.updatedAt),
    }
    if include_services:
        payload["services"] = [
            {
                "id": service.id,
                "name": service.name,
                "price": money(service.price),
                "durationMinutes": service.durationMinutes,
            }
            for service in sorted(row.services, key=lambda item: item.name)
        ]
    return payload


async def public_professionals(db: AsyncSession, salon_id_or_slug: str) -> list[dict]:
    salon_id = await db.scalar(
        select(Salon.id).where(
            *public_salon_conditions(),
            (Salon.id == salon_id_or_slug) | (Salon.slug == salon_id_or_slug),
        )
    )
    if salon_id is None:
        raise not_found("Salon introuvable.")

    staff = (
        await db.scalars(
            select(Professional)
            .options(selectinload(Professional.services))
            .where(
                Professional.salonId == salon_id,
                Professional.isActive.is_(True),
                or_(
                    Professional.userId.is_(None),
                    Professional.user.has(User.isActive.is_(True)),
                ),
            )
        )
    ).all()
    staff = sorted(staff, key=professional_rank_key)

    return [
        {
            "id": row.id,
            "displayName": row.displayName,
            "title": row.title,
            "bio": row.bio,
            "avatarUrl": row.avatarUrl,
            **professional_rating_json(row),
            "services": [
                {
                    "id": service.id,
                    "name": service.name,
                    "price": money(service.price),
                    "durationMinutes": service.durationMinutes,
                }
                for service in sorted(row.services, key=lambda item: item.name)
            ],
        }
        for row in staff
    ]


async def create_professional(
    db: AsyncSession, user: User, salon_id: str, payload
) -> dict:  # noqa: ANN001
    salon = await assert_salon_access(db, salon_id, user)

    if payload.userId:
        linked_user = await db.scalar(
            select(User.id).where(
                User.id == payload.userId,
                User.role == Role.PROFESSIONAL,
                User.isActive.is_(True),
            )
        )
        if linked_user is None:
            raise conflict("Ce compte n’est pas un compte professionnel actif.")
        already = (
            await db.scalar(
                select(func.count())
                .select_from(Professional)
                .where(Professional.userId == linked_user)
            )
            or 0
        )
        if already > 0:
            raise conflict("Ce compte professionnel est déjà rattaché à un salon.")

    row = Professional(
        id=cuid(),
        salonId=salon.id,
        displayName=payload.displayName,
        title=payload.title,
        bio=payload.bio,
        avatarUrl=payload.avatarUrl,
        userId=payload.userId,
        isActive=payload.isActive,
    )
    db.add(row)
    await db.commit()
    await db.refresh(row)
    return professional_json(row)


async def update_professional(
    db: AsyncSession, user: User, professional_id: str, payload
) -> dict:  # noqa: ANN001
    row = await db.scalar(select(Professional).where(Professional.id == professional_id))
    if row is None:
        raise not_found("Professionnel introuvable.")
    await assert_salon_access(db, row.salonId, user)

    data = payload.model_dump(exclude_unset=True)
    for field in ("displayName", "title", "bio", "avatarUrl", "isActive"):
        if field in data:
            # Explicit JSON null must not clear NOT NULL columns.
            if data[field] is None and field in ("displayName", "isActive"):
                continue
            setattr(row, field, data[field])

    await db.commit()
    await db.refresh(row)
    return professional_json(row)


async def assign_services(
    db: AsyncSession, user: User, professional_id: str, service_ids: list[str]
) -> dict:
    row = await db.scalar(select(Professional).where(Professional.id == professional_id))
    if row is None:
        raise not_found("Professionnel introuvable.")
    await assert_salon_access(db, row.salonId, user)

    services = (
        await db.scalars(
            select(Service.id).where(
                Service.id.in_(service_ids), Service.salonId == row.salonId
            )
        )
    ).all()
    if len(services) != len(set(service_ids)):
        raise conflict("Une des prestations n’appartient pas à ce salon.")

    await db.execute(
        delete(ProfessionalService).where(ProfessionalService.professionalId == row.id)
    )
    for service_id in services:
        db.add(ProfessionalService(professionalId=row.id, serviceId=service_id))
    await db.commit()
    return {"professionalId": row.id, "serviceIds": list(services)}


# ------------------------------------------------------------ professional self
async def require_my_professional(db: AsyncSession, user_id: str) -> Professional:
    row = await db.scalar(
        select(Professional)
        .options(selectinload(Professional.salon))
        .where(Professional.userId == user_id)
    )
    if row is None:
        raise not_found("Aucun profil professionnel n’est lié à ce compte.")
    return row


async def self_profile(db: AsyncSession, user_id: str) -> dict:
    row = await require_my_professional(db, user_id)
    services = (
        await db.scalars(
            select(Service)
            .where(Service.salonId == row.salonId, Service.isActive.is_(True))
            .order_by(Service.name.asc())
        )
    ).all()
    return {
        "professional": {
            "id": row.id,
            "displayName": row.displayName,
            "title": row.title,
            "bio": row.bio,
            "avatarUrl": row.avatarUrl,
            "isActive": row.isActive,
        },
        "salon": {
            "id": row.salon.id,
            "name": row.salon.name,
            "slug": row.salon.slug,
            "timezone": row.salon.timezone,
        },
        "services": [
            {
                "id": service.id,
                "name": service.name,
                "price": money(service.price),
                "durationMinutes": service.durationMinutes,
            }
            for service in services
        ],
    }


async def self_exceptions(
    db: AsyncSession,
    user_id: str,
    date_from: Optional[str],
    date_to: Optional[str],
) -> list[dict]:
    row = await require_my_professional(db, user_id)
    filters = [AvailabilityException.professionalId == row.id]
    if date_from:
        filters.append(AvailabilityException.date >= parse_iso_date(date_from))
    if date_to:
        filters.append(AvailabilityException.date <= parse_iso_date(date_to))
    exceptions = (
        await db.scalars(
            select(AvailabilityException)
            .where(*filters)
            .order_by(AvailabilityException.date.asc())
        )
    ).all()
    return [exception_json(item) for item in exceptions]


async def self_create_exception(
    db: AsyncSession, user_id: str, payload: ProfessionalExceptionIn
) -> dict:
    row = await require_my_professional(db, user_id)
    day = parse_iso_date(payload.date)
    existing = await db.scalar(
        select(AvailabilityException.id).where(
            AvailabilityException.professionalId == row.id,
            AvailabilityException.date == day,
        )
    )
    if existing is not None:
        raise conflict("Une exception existe déjà pour cette date.")

    exception = AvailabilityException(
        id=cuid(),
        salonId=row.salonId,
        professionalId=row.id,
        date=day,
        isClosed=payload.isClosed,
        opensAtMinutes=payload.opensAtMinutes,
        closesAtMinutes=payload.closesAtMinutes,
        reason=payload.reason,
    )
    db.add(exception)
    await db.commit()
    await db.refresh(exception)
    return exception_json(exception)


async def self_delete_exception(db: AsyncSession, user_id: str, exception_id: str) -> None:
    row = await require_my_professional(db, user_id)
    exception = await db.scalar(
        select(AvailabilityException).where(
            AvailabilityException.id == exception_id,
            AvailabilityException.professionalId == row.id,
        )
    )
    if exception is None:
        raise not_found("Exception introuvable.")
    await db.delete(exception)
    await db.commit()


async def professional_profile(db: AsyncSession, professional_id: str) -> dict:
    """Public professional profile with the latest published client reviews."""
    row = await db.scalar(
        select(Professional)
        .join(Salon, Salon.id == Professional.salonId)
        .options(
            selectinload(Professional.services),
            selectinload(Professional.salon).selectinload(Salon.city),
        )
        .where(
            Professional.id == professional_id,
            Professional.isActive.is_(True),
            or_(
                Professional.userId.is_(None),
                Professional.user.has(User.isActive.is_(True)),
            ),
            *public_salon_conditions(),
        )
    )
    if row is None:
        raise not_found("Professionnel introuvable.")

    reviews = (
        await db.execute(
            select(Review, User)
            .join(User, User.id == Review.clientId)
            .where(
                Review.professionalId == row.id,
                Review.isPublished.is_(True),
            )
            .order_by(Review.createdAt.desc())
            .limit(20)
        )
    ).all()

    return {
        "professional": {
            "id": row.id,
            "salonId": row.salonId,
            "displayName": row.displayName,
            "title": row.title,
            "bio": row.bio,
            "avatarUrl": row.avatarUrl,
            **professional_rating_json(row),
            "services": [
                {
                    "id": service.id,
                    "name": service.name,
                    "price": money(service.price),
                    "durationMinutes": service.durationMinutes,
                }
                for service in sorted(row.services, key=lambda item: item.name)
            ],
        },
        "salon": {
            "id": row.salon.id,
            "name": row.salon.name,
            "slug": row.salon.slug,
            "coverImage": row.salon.coverImage,
            "city": row.salon.city.name,
            "rating": money(row.salon.ratingAvg) or 0,
            "reviewCount": row.salon.ratingCount,
        },
        "reviews": [
            {
                "id": review.id,
                "rating": review.rating,
                "comment": review.comment,
                "createdAt": iso(review.createdAt),
                "author": {"name": user.fullName},
            }
            for review, user in reviews
        ],
    }
