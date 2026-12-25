from __future__ import annotations

from decimal import Decimal
from typing import Optional

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..errors import conflict, not_found
from ..ids import cuid
from ..errors import AppError
from ..models import Audience, Category, Department, Salon, Service, User
from ..services.salons import assert_salon_access
from ..utils import iso, money


def service_json(row: Service) -> dict:
    return {
        "id": row.id,
        "salonId": row.salonId,
        "categoryId": row.categoryId,
        "departmentId": row.departmentId,
        "departmentName": row.department.name if row.department else None,
        "name": row.name,
        "description": row.description,
        "price": money(row.price),
        "durationMinutes": row.durationMinutes,
        "audience": row.audience.value,
        "isActive": row.isActive,
        "createdAt": iso(row.createdAt),
        "updatedAt": iso(row.updatedAt),
    }


async def _refresh_salon_min_price(db: AsyncSession, salon_id: str) -> None:
    cheapest = await db.scalar(
        select(Service.price)
        .where(Service.salonId == salon_id, Service.isActive.is_(True))
        .order_by(Service.price.asc())
        .limit(1)
    )
    salon = await db.scalar(select(Salon).where(Salon.id == salon_id))
    if salon is not None:
        salon.minPrice = cheapest


async def _assert_category(db: AsyncSession, category_id: Optional[str]) -> None:
    if not category_id:
        return
    exists = await db.scalar(
        select(Category.id).where(Category.id == category_id, Category.isActive.is_(True))
    )
    if exists is None:
        raise conflict("Catégorie inconnue.")


async def _assert_department(
    db: AsyncSession, user: User, salon_id: str, department_id: Optional[str]
) -> None:
    if not department_id:
        return
    from . import subscriptions as subscriptions_service

    if not await subscriptions_service.has_feature(db, user, "departments"):
        raise AppError(
            403,
            "PLAN_UPGRADE_REQUIRED",
            "Les départements sont inclus dans l’offre Business.",
        )
    exists = await db.scalar(
        select(Department.id).where(
            Department.id == department_id,
            Department.salonId == salon_id,
            Department.isActive.is_(True),
        )
    )
    if exists is None:
        raise conflict("Département inconnu pour ce salon.")


async def _load_service(db: AsyncSession, service_id: str) -> Service:
    return await db.scalar(
        select(Service)
        .options(selectinload(Service.department))
        .where(Service.id == service_id)
    )


async def list_owner_services(
    db: AsyncSession, user: User, salon_id: str
) -> list[dict]:
    salon = await assert_salon_access(db, salon_id, user)
    rows = (
        await db.scalars(
            select(Service)
            .options(selectinload(Service.department))
            .where(Service.salonId == salon.id)
            .order_by(Service.isActive.desc(), Service.name.asc())
        )
    ).all()
    return [service_json(row) for row in rows]


async def create_service(
    db: AsyncSession, user: User, salon_id: str, payload
) -> dict:  # noqa: ANN001
    salon = await assert_salon_access(db, salon_id, user)
    await _assert_category(db, payload.categoryId)
    await _assert_department(db, user, salon.id, payload.departmentId)

    row = Service(
        id=cuid(),
        salonId=salon.id,
        categoryId=payload.categoryId,
        departmentId=payload.departmentId,
        name=payload.name,
        description=payload.description,
        price=payload.price,
        durationMinutes=payload.durationMinutes,
        audience=Audience(payload.audience),
        isActive=payload.isActive,
    )
    db.add(row)
    await db.flush()
    await _refresh_salon_min_price(db, salon.id)
    await db.commit()
    row = await _load_service(db, row.id)
    return service_json(row)


async def update_service(
    db: AsyncSession, user: User, service_id: str, payload
) -> dict:  # noqa: ANN001
    row = await db.scalar(select(Service).where(Service.id == service_id))
    if row is None:
        raise not_found("Prestation introuvable.")
    await assert_salon_access(db, row.salonId, user)
    data = payload.model_dump(exclude_unset=True)
    if "categoryId" in data:
        await _assert_category(db, data["categoryId"])
    if "departmentId" in data:
        await _assert_department(db, user, row.salonId, data["departmentId"])

    for field in (
        "name",
        "description",
        "price",
        "durationMinutes",
        "categoryId",
        "departmentId",
        "isActive",
    ):
        if field in data:
            # Explicit JSON null must not clear NOT NULL columns.
            if data[field] is None and field in (
                "name",
                "price",
                "durationMinutes",
                "isActive",
            ):
                continue
            setattr(row, field, data[field])
    if "audience" in data and data["audience"] is not None:
        row.audience = Audience(data["audience"])

    await db.flush()
    await _refresh_salon_min_price(db, row.salonId)
    await db.commit()
    row = await _load_service(db, row.id)
    return service_json(row)


async def set_service_status(
    db: AsyncSession, user: User, service_id: str, is_active: bool
) -> dict:
    row = await db.scalar(select(Service).where(Service.id == service_id))
    if row is None:
        raise not_found("Prestation introuvable.")
    await assert_salon_access(db, row.salonId, user)

    row.isActive = is_active
    await db.flush()
    await _refresh_salon_min_price(db, row.salonId)
    await db.commit()
    # Reload with the department relationship eager-loaded: accessing it on a
    # refreshed instance triggers lazy IO and crashes in an AsyncSession.
    row = await _load_service(db, row.id)
    return service_json(row)
