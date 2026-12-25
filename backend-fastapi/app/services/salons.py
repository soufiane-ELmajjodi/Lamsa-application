from __future__ import annotations

import uuid
from decimal import Decimal
from pathlib import Path
from typing import Any, Optional

from sqlalchemy import and_, case, exists, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..config import settings
from ..errors import bad_request, conflict, not_found
from ..ids import cuid
from ..models import (
    Audience,
    Booking,
    Category,
    City,
    Favorite,
    Professional,
    Review,
    Salon,
    SalonImage,
    SalonStatus,
    Service,
    Subscription,
    SubscriptionFeature,
    User,
)
from ..schemas.salons import CreateSalonIn, SalonListQuery, UpdateSalonIn
from ..utils import iso, js_number, money, page_meta, pagination_from, unique_slug
from .professional_ratings import professional_rank_key, professional_rating_json
from .visibility import public_salon_conditions


# ----------------------------------------------------------------- serializers
async def premium_owner_ids(db: AsyncSession) -> set[str]:
    """Owner ids whose active plan includes premium search visibility."""
    from datetime import datetime, timezone

    rows = await db.scalars(
        select(Subscription.userId)
        .join(
            SubscriptionFeature,
            SubscriptionFeature.planId == Subscription.planId,
        )
        .where(
            SubscriptionFeature.featureKey == "premium_visibility",
            SubscriptionFeature.enabled.is_(True),
            Subscription.status.in_(("TRIAL", "ACTIVE")),
            Subscription.currentPeriodEnd > datetime.now(timezone.utc),
        )
    )
    return set(rows.all())


def _city_json(city: City) -> dict:
    return {"id": city.id, "name": city.name, "slug": city.slug}


def _list_service_json(service: Service) -> dict:
    return {
        "id": service.id,
        "name": service.name,
        "price": money(service.price),
        "durationMinutes": service.durationMinutes,
        "categoryId": service.categoryId,
    }


def _detail_service_json(service: Service) -> dict:
    category = service.category
    return {
        "id": service.id,
        "name": service.name,
        "description": service.description,
        "price": money(service.price),
        "durationMinutes": service.durationMinutes,
        "audience": service.audience.value,
        "category": (
            {"id": category.id, "name": category.name, "slug": category.slug}
            if category is not None
            else None
        ),
    }


def _opening_hour_json(row) -> dict:  # noqa: ANN001
    return {
        "id": row.id,
        "salonId": row.salonId,
        "dayOfWeek": row.dayOfWeek,
        "isClosed": row.isClosed,
        "opensAtMinutes": row.opensAtMinutes,
        "closesAtMinutes": row.closesAtMinutes,
        "createdAt": iso(row.createdAt),
        "updatedAt": iso(row.updatedAt),
    }


def _staff_json(row: Professional) -> dict:
    return {
        "id": row.id,
        "displayName": row.displayName,
        "title": row.title,
        "avatarUrl": row.avatarUrl,
        **professional_rating_json(row),
    }


def salon_list_json(salon: Salon, services: list[Service], counts: dict) -> dict:
    return {
        "id": salon.id,
        "slug": salon.slug,
        "name": salon.name,
        "description": salon.description,
        "address": salon.address,
        "district": salon.district,
        "latitude": js_number(salon.latitude),
        "longitude": js_number(salon.longitude),
        "phone": salon.phone,
        "coverImage": salon.coverImage,
        "businessCategories": salon.businessCategories,
        "specialties": salon.specialties,
        "audience": salon.audience.value,
        "status": salon.status.value,
        "source": salon.source,
        "googleMapsUrl": salon.googleMapsUrl,
        "googleRating": js_number(salon.googleRating),
        "googleRatingCount": salon.googleRatingCount,
        "ratingCount": salon.ratingCount,
        "createdAt": iso(salon.createdAt),
        "city": _city_json(salon.city),
        "services": [_list_service_json(service) for service in services],
        "counts": counts,
        "rating": money(salon.ratingAvg) or 0,
        "reviewCount": salon.ratingCount,
        "minPrice": money(salon.minPrice),
    }


def salon_detail_json(
    salon: Salon,
    services: list[Service],
    counts: dict,
    is_favorite: Optional[bool] = None,
    promotions: Optional[list] = None,
) -> dict:
    from . import promotions as promotions_service

    payload = salon_list_json(salon, services[:3], counts)
    payload.update(
        {
            "timezone": salon.timezone,
            "updatedAt": iso(salon.updatedAt),
            "promotions": [
                promotions_service.public_promotion_json(row)
                for row in (promotions or [])
            ],
            "images": [
                {"id": image.id, "url": image.url, "position": image.position}
                for image in sorted(salon.images, key=lambda item: item.position)
            ],
            "services": [_detail_service_json(service) for service in services],
            "staff": [
                _staff_json(member)
                for member in sorted(salon.staff, key=professional_rank_key)
                if member.isActive
                and (member.user is None or member.user.isActive)
            ],
            "openingHours": (
                [
                    _opening_hour_json(row)
                    for row in sorted(
                        salon.opening_hours, key=lambda item: item.dayOfWeek
                    )
                ]
                or [
                    # Same 24/7 default as availability and GET /opening-hours
                    # until the owner saves their real hours.
                    {
                        "id": None,
                        "salonId": salon.id,
                        "dayOfWeek": day,
                        "isClosed": False,
                        "opensAtMinutes": 0,
                        "closesAtMinutes": 24 * 60,
                        "createdAt": None,
                        "updatedAt": None,
                    }
                    for day in range(7)
                ]
            ),
        }
    )
    # Prisma + JSON.stringify omit undefined: anonymous detail has no such key.
    if is_favorite is not None:
        payload["isFavorite"] = is_favorite
    # The list preview is replaced by the full service list above.
    payload.pop("city", None)
    payload["city"] = _city_json(salon.city)
    return payload


def raw_salon_json(salon: Salon) -> dict:
    """Scalar shape returned by Prisma's create/update in the Express API."""
    return {
        "id": salon.id,
        "ownerId": salon.ownerId,
        "name": salon.name,
        "slug": salon.slug,
        "description": salon.description,
        "address": salon.address,
        "district": salon.district,
        "cityId": salon.cityId,
        "latitude": js_number(salon.latitude),
        "longitude": js_number(salon.longitude),
        "phone": salon.phone,
        "coverImage": salon.coverImage,
        "audience": salon.audience.value,
        "status": salon.status.value,
        "timezone": salon.timezone,
        "source": salon.source,
        "googlePlaceId": salon.googlePlaceId,
        "googleMapsUrl": salon.googleMapsUrl,
        "ratingAvg": str(salon.ratingAvg) if salon.ratingAvg is not None else None,
        "ratingCount": salon.ratingCount,
        "minPrice": str(salon.minPrice) if salon.minPrice is not None else None,
        "createdAt": iso(salon.createdAt),
        "updatedAt": iso(salon.updatedAt),
    }


# -------------------------------------------------------------------- queries
async def _counts_for(db: AsyncSession, salon_ids: list[str]) -> dict[str, dict]:
    counts = {salon_id: {"services": 0, "reviews": 0, "staff": 0} for salon_id in salon_ids}
    if not salon_ids:
        return counts

    service_rows = await db.execute(
        select(Service.salonId, func.count())
        .where(Service.salonId.in_(salon_ids), Service.isActive.is_(True))
        .group_by(Service.salonId)
    )
    for salon_id, count in service_rows.all():
        counts[salon_id]["services"] = int(count)

    review_rows = await db.execute(
        select(Review.salonId, func.count())
        .where(Review.salonId.in_(salon_ids), Review.isPublished.is_(True))
        .group_by(Review.salonId)
    )
    for salon_id, count in review_rows.all():
        counts[salon_id]["reviews"] = int(count)

    staff_rows = await db.execute(
        select(Professional.salonId, func.count())
        .where(
            Professional.salonId.in_(salon_ids),
            Professional.isActive.is_(True),
            or_(
                Professional.userId.is_(None),
                Professional.user.has(User.isActive.is_(True)),
            ),
        )
        .group_by(Professional.salonId)
    )
    for salon_id, count in staff_rows.all():
        counts[salon_id]["staff"] = int(count)

    return counts


async def list_salons(db: AsyncSession, query: SalonListQuery) -> dict:
    page, limit, skip = pagination_from(query.page, query.limit)

    filters = public_salon_conditions()
    if query.audience and query.audience != "ALL":
        filters.append(Salon.audience.in_([Audience(query.audience), Audience.ALL]))

    if query.q:
        pattern = f"%{query.q}%"
        service_match = exists().where(
            and_(
                Service.salonId == Salon.id,
                Service.isActive.is_(True),
                Service.name.ilike(pattern),
            )
        )
        filters.append(or_(Salon.name.ilike(pattern), service_match))

    if query.city:
        filters.append(
            Salon.cityId.in_(
                select(City.id).where(or_(City.slug == query.city, City.id == query.city))
            )
        )

    if query.category:
        category_match = exists().where(
            and_(
                Service.salonId == Salon.id,
                Service.isActive.is_(True),
                Service.categoryId.in_(
                    select(Category.id).where(
                        or_(Category.slug == query.category, Category.id == query.category)
                    )
                ),
            )
        )
        filters.append(category_match)

    if query.minPrice is not None:
        filters.append(Salon.minPrice >= Decimal(str(query.minPrice)))
    if query.maxPrice is not None:
        filters.append(Salon.minPrice <= Decimal(str(query.maxPrice)))
    if query.minRating is not None:
        filters.append(Salon.ratingAvg >= Decimal(str(query.minRating)))

    if query.sort == "price_asc":
        ordering = [Salon.minPrice.asc().nullslast()]
    elif query.sort == "price_desc":
        ordering = [Salon.minPrice.desc().nullslast()]
    elif query.sort == "newest":
        ordering = [Salon.createdAt.desc()]
    else:
        ordering = [Salon.ratingAvg.desc().nullslast(), Salon.ratingCount.desc()]

    premium_ids = await premium_owner_ids(db)
    if premium_ids:
        ordering = [
            case((Salon.ownerId.in_(premium_ids), 0), else_=1),
            *ordering,
        ]

    total = await db.scalar(select(func.count()).select_from(Salon).where(*filters)) or 0
    salons = (
        await db.scalars(
            select(Salon)
            .options(selectinload(Salon.city), selectinload(Salon.services))
            .where(*filters)
            .order_by(*ordering)
            .offset(skip)
            .limit(limit)
        )
    ).all()

    counts = await _counts_for(db, [salon.id for salon in salons])
    items = []
    for salon in salons:
        active = sorted(
            [service for service in salon.services if service.isActive],
            key=lambda service: (service.price, service.name),
        )[:3]
        item = salon_list_json(salon, active, counts[salon.id])
        item["isPremium"] = salon.ownerId in premium_ids
        items.append(item)

    return {"items": items, "meta": page_meta(page, limit, int(total))}


async def _load_detail(db: AsyncSession, salon_id: str) -> Salon:
    salon = await db.scalar(
        select(Salon)
        .options(
            selectinload(Salon.city),
            selectinload(Salon.services).selectinload(Service.category),
            selectinload(Salon.staff).selectinload(Professional.user),
            selectinload(Salon.images),
            selectinload(Salon.opening_hours),
        )
        .where(Salon.id == salon_id)
    )
    if salon is None:
        raise not_found("Salon introuvable.")
    return salon


async def get_public_salon(
    db: AsyncSession, salon_id_or_slug: str, viewer_id: Optional[str] = None
) -> dict:
    salon_id = await db.scalar(
        select(Salon.id).where(
            *public_salon_conditions(),
            or_(Salon.id == salon_id_or_slug, Salon.slug == salon_id_or_slug),
        )
    )
    if salon_id is None:
        raise not_found("Salon introuvable.")

    salon = await _load_detail(db, salon_id)
    is_favorite = None
    if viewer_id:
        is_favorite = (
            await db.scalar(
                select(func.count()).select_from(Favorite).where(
                    Favorite.userId == viewer_id, Favorite.salonId == salon.id
                )
            )
            or 0
        ) > 0

    services = sorted(
        [service for service in salon.services if service.isActive],
        key=lambda service: (service.price, service.name),
    )
    counts_rows = await _counts_for(db, [salon.id])
    from . import promotions as promotions_service

    promotions = await promotions_service.active_promotions(db, salon.id)
    return salon_detail_json(
        salon, services, counts_rows[salon.id], is_favorite, promotions
    )


async def get_salon_services(db: AsyncSession, salon_id_or_slug: str) -> list[dict]:
    salon_id = await db.scalar(
        select(Salon.id).where(
            *public_salon_conditions(),
            or_(Salon.id == salon_id_or_slug, Salon.slug == salon_id_or_slug),
        )
    )
    if salon_id is None:
        raise not_found("Salon introuvable.")

    services = (
        await db.scalars(
            select(Service)
            .options(
                selectinload(Service.category),
                selectinload(Service.professionals),
            )
            .where(Service.salonId == salon_id, Service.isActive.is_(True))
            .order_by(Service.price.asc())
        )
    ).all()

    return [
        {
            "id": service.id,
            "name": service.name,
            "description": service.description,
            "price": money(service.price),
            "durationMinutes": service.durationMinutes,
            "audience": service.audience.value,
            "category": (
                {
                    "id": service.category.id,
                    "name": service.category.name,
                    "slug": service.category.slug,
                }
                if service.category is not None
                else None
            ),
            "professionals": [
                {"id": member.id, "displayName": member.displayName}
                for member in sorted(service.professionals, key=lambda item: item.displayName)
            ],
        }
        for service in services
    ]


async def list_salon_reviews(
    db: AsyncSession, salon_id_or_slug: str, page: int, limit: int
) -> dict:
    salon_id = await db.scalar(
        select(Salon.id).where(
            *public_salon_conditions(),
            or_(Salon.id == salon_id_or_slug, Salon.slug == salon_id_or_slug),
        )
    )
    if salon_id is None:
        raise not_found("Salon introuvable.")

    page, limit, skip = pagination_from(page, limit)
    total = (
        await db.scalar(
            select(func.count()).select_from(Review).where(
                Review.salonId == salon_id, Review.isPublished.is_(True)
            )
        )
        or 0
    )
    rows = (
        await db.execute(
            select(Review, User, Professional)
            .join(User, User.id == Review.clientId)
            .outerjoin(Professional, Professional.id == Review.professionalId)
            .where(Review.salonId == salon_id, Review.isPublished.is_(True))
            .order_by(Review.createdAt.desc())
            .offset(skip)
            .limit(limit)
        )
    ).all()

    items = [
        {
            "id": review.id,
            "rating": review.rating,
            "comment": review.comment,
            "createdAt": iso(review.createdAt),
            "author": {"id": user.id, "name": user.fullName},
            "professional": (
                {"id": professional.id, "displayName": professional.displayName}
                if professional is not None
                else None
            ),
        }
        for review, user, professional in rows
    ]
    return {"items": items, "meta": page_meta(page, limit, int(total))}


# ----------------------------------------------------------------- owner side
async def list_owner_salons(db: AsyncSession, owner_id: str) -> list[dict]:
    """The caller's salons with every staff member (active or not)."""
    salons = (
        await db.scalars(
            select(Salon)
            .options(
                selectinload(Salon.city),
                selectinload(Salon.staff),
                selectinload(Salon.images),
            )
            .where(Salon.ownerId == owner_id)
            .order_by(Salon.createdAt.asc())
        )
    ).all()
    return [
        {
            "id": salon.id,
            "name": salon.name,
            "slug": salon.slug,
            "status": salon.status.value,
            "address": salon.address,
            "district": salon.district,
            "phone": salon.phone,
            "coverImage": salon.coverImage,
            "latitude": js_number(salon.latitude),
            "longitude": js_number(salon.longitude),
            "ratingAvg": money(salon.ratingAvg) or 0,
            "ratingCount": salon.ratingCount,
            "minPrice": money(salon.minPrice),
            "businessCategories": salon.businessCategories,
            "specialties": salon.specialties,
            "timezone": salon.timezone,
            "city": {"id": salon.city.id, "name": salon.city.name},
            "images": [
                {"id": image.id, "url": image.url, "position": image.position}
                for image in sorted(
                    salon.images, key=lambda item: (item.position, item.createdAt)
                )
            ],
            "staff": [
                {
                    "id": member.id,
                    "displayName": member.displayName,
                    "title": member.title,
                    "isActive": member.isActive,
                }
                for member in sorted(salon.staff, key=lambda item: item.displayName)
            ],
        }
        for salon in salons
    ]


async def assert_salon_access(db: AsyncSession, salon_id_or_slug: str, user: User) -> Salon:
    salon = await db.scalar(
        select(Salon).where(or_(Salon.id == salon_id_or_slug, Salon.slug == salon_id_or_slug))
    )
    if salon is None:
        raise not_found("Salon introuvable.")
    if user.role != "ADMIN" and salon.ownerId != user.id:
        # 404 rather than 403: do not reveal that someone else's salon exists.
        raise not_found("Salon introuvable.")
    return salon


async def _assert_owner_only(db: AsyncSession, salon_id_or_slug: str, owner_id: str) -> Salon:
    salon = await db.scalar(
        select(Salon).where(or_(Salon.id == salon_id_or_slug, Salon.slug == salon_id_or_slug))
    )
    if salon is None or salon.ownerId != owner_id:
        raise not_found("Salon introuvable.")
    return salon


async def create_salon(db: AsyncSession, owner_id: str, payload: CreateSalonIn) -> dict:
    city = await db.scalar(select(City.id).where(City.id == payload.cityId))
    if city is None:
        raise conflict("Ville inconnue.")

    duplicate_name = await db.scalar(
        select(Salon.id).where(
            Salon.ownerId == owner_id,
            func.lower(Salon.name) == payload.name.lower(),
        )
    )
    if duplicate_name is not None:
        raise conflict("Vous avez déjà enregistré un salon avec ce nom.")

    duplicate_listing = await db.scalar(
        select(Salon.id).where(
            func.lower(Salon.name) == payload.name.lower(),
            func.lower(Salon.address) == payload.address.lower(),
            Salon.cityId == payload.cityId,
        )
    )
    if duplicate_listing is not None:
        raise conflict("Un salon avec ce nom et cette adresse existe déjà.")

    slug = await unique_slug(db, Salon, payload.name)
    salon = Salon(
        id=cuid(),
        ownerId=owner_id,
        name=payload.name,
        slug=slug,
        description=payload.description,
        address=payload.address,
        district=payload.district,
        cityId=payload.cityId,
        latitude=payload.latitude,
        longitude=payload.longitude,
        phone=payload.phone,
        coverImage=payload.coverImage,
        audience=Audience(payload.audience),
        status=(
            SalonStatus.APPROVED
            if settings.AUTO_APPROVE_NEW_SALONS
            else SalonStatus.PENDING
        ),
        timezone=payload.timezone,
    )
    db.add(salon)
    await db.commit()
    await db.refresh(salon)
    return raw_salon_json(salon)


async def update_salon(
    db: AsyncSession, owner_id: str, salon_id: str, payload: UpdateSalonIn
) -> dict:
    salon = await _assert_owner_only(db, salon_id, owner_id)

    data = payload.model_dump(exclude_unset=True)
    city_name = data.pop("cityName", None)
    if city_name:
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
        data["cityId"] = city.id
    if "cityId" in data and data["cityId"] is not None:
        city = await db.scalar(select(City.id).where(City.id == data["cityId"]))
        if city is None:
            raise conflict("Ville inconnue.")

    for field in (
        "name",
        "description",
        "address",
        "district",
        "cityId",
        "latitude",
        "longitude",
        "phone",
        "coverImage",
        "timezone",
    ):
        if field in data:
            # Explicit JSON null must not clear NOT NULL columns.
            if data[field] is None and field in (
                "name",
                "address",
                "cityId",
                "timezone",
            ):
                continue
            setattr(salon, field, data[field])
    if "audience" in data and data["audience"] is not None:
        salon.audience = Audience(data["audience"])

    await db.commit()
    await db.refresh(salon)
    return raw_salon_json(salon)


async def add_salon_image(
    db: AsyncSession,
    owner_id: str,
    salon_id: str,
    url: str,
    position: Optional[int] = None,
) -> dict:
    salon = await _assert_owner_only(db, salon_id, owner_id)
    count = (
        await db.scalar(
            select(func.count()).select_from(SalonImage).where(SalonImage.salonId == salon.id)
        )
        or 0
    )
    if count >= 12:
        raise conflict("Maximum 12 photos par salon.")

    image = SalonImage(
        id=cuid(),
        salonId=salon.id,
        url=url,
        position=position if position is not None else int(count),
    )
    db.add(image)
    await db.commit()
    await db.refresh(image)
    return {
        "id": image.id,
        "salonId": image.salonId,
        "url": image.url,
        "position": image.position,
        "createdAt": iso(image.createdAt),
    }


async def delete_salon_image(
    db: AsyncSession, owner_id: str, salon_id: str, image_id: str
) -> None:
    salon = await _assert_owner_only(db, salon_id, owner_id)
    image = await db.scalar(
        select(SalonImage).where(SalonImage.id == image_id, SalonImage.salonId == salon.id)
    )
    if image is None:
        raise not_found("Photo introuvable.")
    _remove_uploaded_file(image.url)
    if salon.coverImage == image.url:
        salon.coverImage = None
    await db.delete(image)
    await db.commit()


_IMAGE_TYPES = {
    "image/jpeg": ".jpg",
    "image/jpg": ".jpg",
    "image/png": ".png",
    "image/webp": ".webp",
}


def _image_json(image: SalonImage) -> dict:
    return {
        "id": image.id,
        "salonId": image.salonId,
        "url": image.url,
        "position": image.position,
        "createdAt": iso(image.createdAt),
    }


def _remove_uploaded_file(url: str) -> None:
    """Deletes a file this API wrote under /uploads (never external URLs)."""
    if not url.startswith("/uploads/"):
        return
    path = (settings.upload_path / url[len("/uploads/") :]).resolve()
    if settings.upload_path in path.parents:
        try:
            path.unlink()
        except OSError:
            pass


async def list_salon_images(
    db: AsyncSession, owner_id: str, salon_id: str
) -> list[dict]:
    salon = await _assert_owner_only(db, salon_id, owner_id)
    rows = (
        await db.scalars(
            select(SalonImage)
            .where(SalonImage.salonId == salon.id)
            .order_by(SalonImage.position.asc(), SalonImage.createdAt.asc())
        )
    ).all()
    return [_image_json(row) for row in rows]


async def save_salon_image(
    db: AsyncSession,
    owner_id: str,
    salon_id: str,
    data: bytes,
    content_type: Optional[str],
    filename: str,
    position: Optional[int] = None,
    make_cover: bool = False,
) -> dict:
    """Stores a real uploaded file on disk and records its URL in PostgreSQL."""
    salon = await _assert_owner_only(db, salon_id, owner_id)
    count = int(
        await db.scalar(
            select(func.count()).select_from(SalonImage).where(
                SalonImage.salonId == salon.id
            )
        )
        or 0
    )
    if count >= 12:
        raise conflict("Maximum 12 photos par salon.")

    mime = (content_type or "").split(";")[0].strip().lower()
    extension = _IMAGE_TYPES.get(mime)
    if extension is None:
        suffix = Path(filename or "").suffix.lower()
        extension = {
            ".jpg": ".jpg",
            ".jpeg": ".jpg",
            ".png": ".png",
            ".webp": ".webp",
        }.get(suffix)
    if extension is None:
        raise bad_request("Format d’image pris en charge : JPEG, PNG ou WebP.")
    if not data:
        raise bad_request("Le fichier image est vide.")
    if len(data) > settings.MAX_UPLOAD_MB * 1024 * 1024:
        raise bad_request(f"L’image dépasse {settings.MAX_UPLOAD_MB} Mo.")

    folder = settings.upload_path / "salons" / salon.id
    folder.mkdir(parents=True, exist_ok=True)
    stored_name = f"{uuid.uuid4().hex}{extension}"
    (folder / stored_name).write_bytes(data)
    url = f"/uploads/salons/{salon.id}/{stored_name}"

    image = SalonImage(
        id=cuid(),
        salonId=salon.id,
        url=url,
        position=position if position is not None else count,
    )
    db.add(image)
    # The first photo doubles as the cover image when none is set yet.
    if make_cover or not salon.coverImage:
        salon.coverImage = url
    await db.commit()
    await db.refresh(image)
    return _image_json(image)


async def reorder_salon_image(
    db: AsyncSession,
    owner_id: str,
    salon_id: str,
    image_id: str,
    position: int,
) -> dict:
    salon = await _assert_owner_only(db, salon_id, owner_id)
    image = await db.scalar(
        select(SalonImage).where(
            SalonImage.id == image_id, SalonImage.salonId == salon.id
        )
    )
    if image is None:
        raise not_found("Photo introuvable.")
    image.position = position
    await db.commit()
    await db.refresh(image)
    return _image_json(image)
