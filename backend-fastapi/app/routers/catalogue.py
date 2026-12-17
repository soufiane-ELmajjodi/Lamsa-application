from __future__ import annotations

from typing import Literal, Optional

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..db import get_db
from ..models import Audience, Category, City, Salon, Service
from ..services.visibility import public_salon_conditions
from ..utils import data_response, money

router = APIRouter(tags=["Catalogue"])


@router.get("/services")
async def list_services(db: AsyncSession = Depends(get_db)) -> dict:
    services = (
        await db.scalars(
            select(Service)
            .join(Salon, Salon.id == Service.salonId)
            .options(selectinload(Service.salon).selectinload(Salon.city))
            .where(Service.isActive.is_(True), *public_salon_conditions())
            .order_by(Service.name.asc(), Service.price.asc(), Salon.name.asc())
        )
    ).all()
    return data_response(
        [
            {
                "id": service.id,
                "name": service.name,
                "price": money(service.price),
                "durationMinutes": service.durationMinutes,
                "categoryId": service.categoryId,
                "salonId": service.salonId,
                "salon": {
                    "id": service.salon.id,
                    "name": service.salon.name,
                    "description": service.salon.description,
                    "address": service.salon.address,
                    "district": service.salon.district,
                    "latitude": service.salon.latitude,
                    "longitude": service.salon.longitude,
                    "phone": service.salon.phone,
                    "coverImage": service.salon.coverImage,
                    "audience": service.salon.audience.value,
                    "status": service.salon.status.value,
                    "rating": money(service.salon.ratingAvg) or 0,
                    "reviewCount": service.salon.ratingCount,
                    "minPrice": money(service.salon.minPrice),
                    "city": {
                        "id": service.salon.city.id,
                        "name": service.salon.city.name,
                    },
                },
            }
            for service in services
        ]
    )


@router.get("/cities")
async def list_cities(db: AsyncSession = Depends(get_db)) -> dict:
    count_rows = (
        await db.execute(
            select(Salon.cityId, func.count(Salon.id))
            .where(*public_salon_conditions())
            .group_by(Salon.cityId)
        )
    ).all()
    counts = {city_id: int(count) for city_id, count in count_rows}
    cities = (
        await db.scalars(select(City).order_by(City.name.asc()))
    ).all()

    return data_response(
        [
            {
                "id": city.id,
                "name": city.name,
                "slug": city.slug,
                "region": city.region,
                "latitude": city.latitude,
                "longitude": city.longitude,
                "salonCount": counts.get(city.id, 0),
            }
            for city in cities
        ]
    )


@router.get("/categories")
async def list_categories(
    audience: Optional[Literal["MEN", "WOMEN", "ALL"]] = Query(default=None),
    db: AsyncSession = Depends(get_db),
) -> dict:
    # Expose every active service type: the home page presents them as the
    # app's service catalogue, even before a real establishment is registered.
    # `salonCount` tells the client how many public salons currently offer it.
    filters = [Category.isActive.is_(True)]
    if audience and audience != "ALL":
        filters.append(Category.audience.in_([Audience(audience), Audience.ALL]))

    categories = (
        await db.scalars(
            select(Category)
            .where(*filters)
            .order_by(Category.position.asc(), Category.name.asc())
        )
    ).all()

    count_rows = (
        await db.execute(
            select(
                Service.categoryId,
                func.count(func.distinct(Service.salonId)),
            )
            .join(Salon, Salon.id == Service.salonId)
            .where(
                Service.isActive.is_(True),
                Service.categoryId.is_not(None),
                *public_salon_conditions(require_active_service=False),
            )
            .group_by(Service.categoryId)
        )
    ).all()
    counts = {category_id: int(count) for category_id, count in count_rows}

    return data_response(
        [
            {
                "id": category.id,
                "name": category.name,
                "slug": category.slug,
                "icon": category.icon,
                "audience": category.audience.value,
                "salonCount": counts.get(category.id, 0),
            }
            for category in categories
        ]
    )
