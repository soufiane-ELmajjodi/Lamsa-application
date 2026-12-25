from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, Path, Query
from sqlalchemy import func, select, update
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..db import get_db
from ..deps import require_roles
from ..errors import conflict, not_found
from ..ids import cuid
from ..models import (
    Audience,
    Booking,
    BookingStatus,
    Category,
    City,
    RefreshToken,
    Review,
    Role,
    Salon,
    SalonStatus,
    User,
)
from ..schemas.admin import (
    AdminDiscoveryImportIn,
    AdminReviewsQuery,
    AdminSalonsQuery,
    AdminUpdateUserIn,
    AdminUsersQuery,
    AdminSalonStatusIn,
    AdminReviewPatchIn,
    CategoryIn,
    CategoryPatchIn,
    CityIn,
    CityPatchIn,
)
from ..services import discovery as discovery_service
from ..services.professional_ratings import recalculate_professional_rating
from ..services.reviews import recalculate_salon_rating
from ..utils import (
    data_response,
    iso,
    money,
    page_meta,
    page_response,
    pagination_from,
    unique_slug,
)

router = APIRouter(prefix="/admin", tags=["Admin"])
admin_guard = require_roles(Role.ADMIN)


# ------------------------------------------------------------------- users
@router.get("/users")
async def list_users(
    query: Annotated[AdminUsersQuery, Query()],
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    page, limit, skip = pagination_from(query.page, query.limit)
    filters = []
    if query.role:
        filters.append(User.role == Role(query.role))
    if query.isActive is not None:
        filters.append(User.isActive == query.isActive)
    if query.q:
        pattern = f"%{query.q}%"
        filters.append(User.fullName.ilike(pattern) | User.email.ilike(pattern))

    total = await db.scalar(select(func.count()).select_from(User).where(*filters)) or 0
    users = (
        await db.scalars(
            select(User)
            .where(*filters)
            .order_by(User.createdAt.desc())
            .offset(skip)
            .limit(limit)
        )
    ).all()
    user_ids = [user.id for user in users]

    booking_counts = dict(
        (
            await db.execute(
                select(Booking.clientId, func.count())
                .where(Booking.clientId.in_(user_ids))
                .group_by(Booking.clientId)
            )
        ).all()
    ) if user_ids else {}
    salon_counts = dict(
        (
            await db.execute(
                select(Salon.ownerId, func.count())
                .where(Salon.ownerId.in_(user_ids))
                .group_by(Salon.ownerId)
            )
        ).all()
    ) if user_ids else {}

    items = [
        {
            "id": user.id,
            "fullName": user.fullName,
            "email": user.email,
            "phone": user.phone,
            "role": user.role.value,
            "isActive": user.isActive,
            "createdAt": iso(user.createdAt),
            "_count": {
                "bookings": int(booking_counts.get(user.id, 0)),
                "salons": int(salon_counts.get(user.id, 0)),
            },
        }
        for user in users
    ]
    return page_response(items, page, limit, int(total))


@router.patch("/users/{user_id}")
async def update_user(
    user_id: Annotated[str, Path(min_length=1)],
    payload: AdminUpdateUserIn,
    admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    if user_id == admin.id and (
        payload.role is not None or payload.isActive is False
    ):
        raise conflict(
            "Un administrateur ne peut pas modifier son propre rôle ou se désactiver."
        )

    user = await db.scalar(select(User).where(User.id == user_id))
    if user is None:
        raise not_found("Ressource introuvable.")
    if payload.role is not None:
        user.role = Role(payload.role)
    if payload.isActive is not None:
        user.isActive = payload.isActive

    if payload.isActive is False:
        await db.execute(
            update(RefreshToken)
            .where(RefreshToken.userId == user.id, RefreshToken.revokedAt.is_(None))
            .values(revokedAt=func.now())
        )
    await db.commit()
    await db.refresh(user)
    return data_response(
        {
            "id": user.id,
            "fullName": user.fullName,
            "email": user.email,
            "role": user.role.value,
            "isActive": user.isActive,
        }
    )


# ------------------------------------------------------------------ salons
@router.get("/salons")
async def list_salons(
    query: Annotated[AdminSalonsQuery, Query()],
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    page, limit, skip = pagination_from(query.page, query.limit)
    filters = []
    if query.status:
        filters.append(Salon.status == SalonStatus(query.status))
    if query.q:
        filters.append(Salon.name.ilike(f"%{query.q}%"))

    total = await db.scalar(select(func.count()).select_from(Salon).where(*filters)) or 0
    rows = (
        await db.execute(
            select(Salon, City, User)
            .join(City, City.id == Salon.cityId)
            .join(User, User.id == Salon.ownerId)
            .where(*filters)
            .order_by(Salon.createdAt.desc())
            .offset(skip)
            .limit(limit)
        )
    ).all()

    items = [
        {
            "id": salon.id,
            "name": salon.name,
            "slug": salon.slug,
            "status": salon.status.value,
            "address": salon.address,
            "audience": salon.audience.value,
            "rating": money(salon.ratingAvg) or 0,
            "ratingCount": salon.ratingCount,
            "source": salon.source,
            "googlePlaceId": salon.googlePlaceId,
            "createdAt": iso(salon.createdAt),
            "city": {"id": city.id, "name": city.name},
            "owner": {
                "id": owner.id,
                "fullName": owner.fullName,
                "email": owner.email,
            },
        }
        for salon, city, owner in rows
    ]
    return page_response(items, page, limit, int(total))


@router.patch("/salons/{salon_id}/status")
async def set_salon_status(
    salon_id: Annotated[str, Path(min_length=1)],
    payload: AdminSalonStatusIn,
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    salon = await db.scalar(select(Salon).where(Salon.id == salon_id))
    if salon is None:
        raise not_found("Ressource introuvable.")
    salon.status = SalonStatus(payload.status)
    await db.commit()
    await db.refresh(salon)
    return data_response(
        {"id": salon.id, "name": salon.name, "status": salon.status.value}
    )


# ------------------------------------------------------- google discovery
@router.post("/discovery/import", status_code=201)
async def import_google_places(
    payload: AdminDiscoveryImportIn,
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    """Search Google Maps for a city and create pending Salon fiches.

    The results are deliberately not public until an admin approves them:
    approved fiches then appear in the client's city sections on the home page.
    """
    result = await discovery_service.import_google_places(
        db,
        city_name=payload.city,
        categories=payload.categories or None,
        limit_per_category=payload.limitPerCategory,
        auto_approve=payload.autoApprove,
    )
    return data_response(result)


@router.get("/discovery/categories")
async def list_discovery_categories(
    _admin: User = Depends(admin_guard),
) -> dict:
    return data_response(
        [
            {"key": key, **definition}
            for key, definition in discovery_service.DISCOVERY_CATEGORIES.items()
        ]
    )


# ----------------------------------------------------------------- reviews
@router.get("/reviews")
async def list_reviews(
    query: Annotated[AdminReviewsQuery, Query()],
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    page, limit, skip = pagination_from(query.page, query.limit)
    filters = []
    if query.isPublished is not None:
        filters.append(Review.isPublished == query.isPublished)
    if query.q:
        filters.append(Review.comment.ilike(f"%{query.q}%"))

    total = await db.scalar(select(func.count()).select_from(Review).where(*filters)) or 0
    rows = (
        await db.execute(
            select(Review, Salon, User)
            .join(Salon, Salon.id == Review.salonId)
            .join(User, User.id == Review.clientId)
            .where(*filters)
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
            "isPublished": review.isPublished,
            "createdAt": iso(review.createdAt),
            "salon": {"id": salon.id, "name": salon.name},
            "client": {"id": client.id, "fullName": client.fullName},
        }
        for review, salon, client in rows
    ]
    return page_response(items, page, limit, int(total))


@router.patch("/reviews/{review_id}")
async def patch_review(
    review_id: Annotated[str, Path(min_length=1)],
    payload: AdminReviewPatchIn,
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    review = await db.scalar(select(Review).where(Review.id == review_id))
    if review is None:
        raise not_found("Avis introuvable.")

    review.isPublished = payload.isPublished
    await db.flush()
    await recalculate_salon_rating(db, review.salonId)
    if review.professionalId:
        await recalculate_professional_rating(db, review.professionalId)
    await db.commit()
    await db.refresh(review)
    return data_response(
        {
            "id": review.id,
            "salonId": review.salonId,
            "clientId": review.clientId,
            "bookingId": review.bookingId,
            "professionalId": review.professionalId,
            "rating": review.rating,
            "comment": review.comment,
            "isPublished": review.isPublished,
            "createdAt": iso(review.createdAt),
            "updatedAt": iso(review.updatedAt),
        }
    )


# --------------------------------------------------------------- catalogue
@router.post("/cities", status_code=201)
async def create_city(
    payload: CityIn,
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    slug = await unique_slug(db, City, payload.name)
    city = City(
        id=cuid(),
        name=payload.name,
        slug=slug,
        region=payload.region,
        latitude=payload.latitude,
        longitude=payload.longitude,
    )
    db.add(city)
    await db.commit()
    await db.refresh(city)
    return data_response(_city_json(city))


@router.patch("/cities/{city_id}")
async def update_city(
    city_id: Annotated[str, Path(min_length=1)],
    payload: CityPatchIn,
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    city = await db.scalar(select(City).where(City.id == city_id))
    if city is None:
        raise not_found("Ressource introuvable.")
    for field, value in payload.model_dump(exclude_unset=True).items():
        # Explicit null must not clear the NOT NULL name column.
        if field == "name" and value is None:
            continue
        setattr(city, field, value)
    await db.commit()
    await db.refresh(city)
    return data_response(_city_json(city))


@router.post("/categories", status_code=201)
async def create_category(
    payload: CategoryIn,
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    slug = await unique_slug(db, Category, payload.name)
    category = Category(
        id=cuid(),
        name=payload.name,
        slug=slug,
        icon=payload.icon,
        audience=Audience(payload.audience) if payload.audience else Audience.ALL,
        position=payload.position if payload.position is not None else 0,
        isActive=payload.isActive if payload.isActive is not None else True,
    )
    db.add(category)
    await db.commit()
    await db.refresh(category)
    return data_response(_category_json(category))


@router.patch("/categories/{category_id}")
async def update_category(
    category_id: Annotated[str, Path(min_length=1)],
    payload: CategoryPatchIn,
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    category = await db.scalar(select(Category).where(Category.id == category_id))
    if category is None:
        raise not_found("Ressource introuvable.")
    data = payload.model_dump(exclude_unset=True)
    for field in ("name", "icon", "position", "isActive"):
        if field in data:
            # Explicit null must not clear NOT NULL columns.
            if data[field] is None and field in ("name", "position", "isActive"):
                continue
            setattr(category, field, data[field])
    if "audience" in data and data["audience"] is not None:
        category.audience = Audience(data["audience"])
    await db.commit()
    await db.refresh(category)
    return data_response(_category_json(category))


@router.get("/stats")
async def stats(
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    async def count(model, *filters) -> int:  # noqa: ANN001
        return int(await db.scalar(select(func.count()).select_from(model).where(*filters)) or 0)

    return data_response(
        {
            "users": await count(User),
            "salons": await count(Salon),
            "pendingSalons": await count(Salon, Salon.status == SalonStatus.PENDING),
            "bookings": await count(Booking),
            "upcomingBookings": await count(
                Booking,
                Booking.status.in_([BookingStatus.PENDING, BookingStatus.CONFIRMED]),
                Booking.startAt >= func.now(),
            ),
        }
    )


def _city_json(city: City) -> dict:
    return {
        "id": city.id,
        "name": city.name,
        "slug": city.slug,
        "region": city.region,
        "latitude": city.latitude,
        "longitude": city.longitude,
        "createdAt": iso(city.createdAt),
        "updatedAt": iso(city.updatedAt),
    }


def _category_json(category: Category) -> dict:
    return {
        "id": category.id,
        "name": category.name,
        "slug": category.slug,
        "icon": category.icon,
        "audience": category.audience.value,
        "position": category.position,
        "isActive": category.isActive,
        "createdAt": iso(category.createdAt),
        "updatedAt": iso(category.updatedAt),
    }
