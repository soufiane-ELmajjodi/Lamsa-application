"""Owner-defined departments grouping salon services (BUSINESS feature)."""

from __future__ import annotations

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..errors import conflict, not_found
from ..ids import cuid
from ..models import Department, Service, User
from ..services.salons import assert_salon_access
from ..utils import iso


def department_json(row: Department, service_count: int = 0) -> dict:
    return {
        "id": row.id,
        "salonId": row.salonId,
        "name": row.name,
        "description": row.description,
        "isActive": row.isActive,
        "serviceCount": service_count,
        "createdAt": iso(row.createdAt),
        "updatedAt": iso(row.updatedAt),
    }


async def _service_counts(db: AsyncSession, department_ids: list[str]) -> dict:
    if not department_ids:
        return {}
    rows = (
        await db.execute(
            select(Service.departmentId, func.count())
            .where(Service.departmentId.in_(department_ids))
            .group_by(Service.departmentId)
        )
    ).all()
    return {key: count for key, count in rows}


async def list_departments(db: AsyncSession, user: User, salon_id: str) -> list[dict]:
    salon = await assert_salon_access(db, salon_id, user)
    rows = (
        await db.scalars(
            select(Department)
            .where(Department.salonId == salon.id)
            .order_by(Department.createdAt.asc())
        )
    ).all()
    counts = await _service_counts(db, [row.id for row in rows])
    return [department_json(row, counts.get(row.id, 0)) for row in rows]


async def create_department(db: AsyncSession, user: User, salon_id: str, payload) -> dict:
    salon = await assert_salon_access(db, salon_id, user)
    existing = await db.scalar(
        select(Department.id).where(
            Department.salonId == salon.id,
            func.lower(Department.name) == payload.name.lower(),
        )
    )
    if existing is not None:
        raise conflict("Un département porte déjà ce nom.")
    row = Department(
        id=cuid(),
        salonId=salon.id,
        name=payload.name,
        description=payload.description or None,
        isActive=payload.isActive,
    )
    db.add(row)
    await db.commit()
    await db.refresh(row)
    return department_json(row, 0)


async def update_department(
    db: AsyncSession, user: User, department_id: str, payload
) -> dict:
    row = await db.scalar(select(Department).where(Department.id == department_id))
    if row is None:
        raise not_found("Département introuvable.")
    await assert_salon_access(db, row.salonId, user)
    if payload.name is not None:
        name = payload.name.strip()
        duplicate = await db.scalar(
            select(Department.id).where(
                Department.salonId == row.salonId,
                Department.id != row.id,
                func.lower(Department.name) == name.lower(),
            )
        )
        if duplicate is not None:
            raise conflict("Un département porte déjà ce nom.")
        row.name = name
    if payload.description is not None:
        row.description = payload.description or None
    if payload.isActive is not None:
        row.isActive = payload.isActive
    await db.commit()
    count = (
        await db.scalar(
            select(func.count()).select_from(Service).where(Service.departmentId == row.id)
        )
        or 0
    )
    return department_json(row, int(count))


async def delete_department(db: AsyncSession, user: User, department_id: str) -> None:
    row = await db.scalar(select(Department).where(Department.id == department_id))
    if row is None:
        raise not_found("Département introuvable.")
    await assert_salon_access(db, row.salonId, user)
    await db.delete(row)
    await db.commit()
