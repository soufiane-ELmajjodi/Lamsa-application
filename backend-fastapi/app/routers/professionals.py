from __future__ import annotations

from typing import Annotated, Optional

from fastapi import APIRouter, Depends, Path, Query, Response
from sqlalchemy.ext.asyncio import AsyncSession

from ..db import get_db
from ..deps import require_roles
from ..models import Role, User
from ..schemas.hours import ProfessionalExceptionIn
from ..schemas.professionals import (
    CreateProfessionalIn,
    ServiceAssignmentIn,
    UpdateProfessionalIn,
)
from ..services import professionals as professionals_service
from ..services import team as team_service
from ..subscription_deps import active_employee, require_plan_feature
from ..utils import data_response

ISO_DATE_PATTERN = r"^\d{4}-\d{2}-\d{2}$"

public_router = APIRouter(prefix="/salons", tags=["Professionals"])
profile_router = APIRouter(prefix="/professionals", tags=["Professionals"])


@profile_router.get("/{professional_id}")
async def professional_profile(
    professional_id: Annotated[str, Path(min_length=1)],
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await professionals_service.professional_profile(db, professional_id)
    )


@public_router.get("/salons/{salon_id}/professionals")
async def professionals_legacy_path(
    salon_id: Annotated[str, Path(min_length=1)],
    db: AsyncSession = Depends(get_db),
) -> dict:
    """Actual Express path (router mounted with a duplicated `/salons`)."""
    return data_response(await professionals_service.public_professionals(db, salon_id))


@public_router.get("/{salon_id}/professionals")
async def professionals(
    salon_id: Annotated[str, Path(min_length=1)],
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await professionals_service.public_professionals(db, salon_id))


owner_router = APIRouter(prefix="/owner", tags=["Owner"])
owner_guard = require_roles(Role.SALON_OWNER, Role.ADMIN)


@owner_router.post("/salons/{salon_id}/professionals", status_code=201)
async def create_professional(
    salon_id: Annotated[str, Path(min_length=1)],
    payload: CreateProfessionalIn,
    user: User = Depends(require_plan_feature("staff_management")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await professionals_service.create_professional(db, user, salon_id, payload)
    )


@owner_router.patch("/professionals/{professional_id}")
async def update_professional(
    professional_id: Annotated[str, Path(min_length=1)],
    payload: UpdateProfessionalIn,
    user: User = Depends(require_plan_feature("staff_management")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await professionals_service.update_professional(db, user, professional_id, payload)
    )


@owner_router.put("/professionals/{professional_id}/services")
async def assign_services(
    professional_id: Annotated[str, Path(min_length=1)],
    payload: ServiceAssignmentIn,
    user: User = Depends(require_plan_feature("staff_management")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await professionals_service.assign_services(
            db, user, professional_id, payload.serviceIds
        )
    )


self_router = APIRouter(prefix="/professional", tags=["Professional"])
@self_router.get("/me")
async def my_profile(
    user: User = Depends(active_employee),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await professionals_service.self_profile(db, user.id))


@self_router.get("/schedule")
async def my_schedule(
    user: User = Depends(active_employee),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await team_service.self_schedule(db, user.id))


@self_router.get("/exceptions")
async def my_exceptions(
    from_: Optional[str] = Query(default=None, alias="from", pattern=ISO_DATE_PATTERN),
    to: Optional[str] = Query(default=None, pattern=ISO_DATE_PATTERN),
    user: User = Depends(active_employee),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await professionals_service.self_exceptions(db, user.id, from_, to)
    )


@self_router.post("/exceptions", status_code=201)
async def create_my_exception(
    payload: ProfessionalExceptionIn,
    user: User = Depends(active_employee),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await professionals_service.self_create_exception(db, user.id, payload)
    )


@self_router.delete("/exceptions/{exception_id}", status_code=204)
async def delete_my_exception(
    exception_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(active_employee),
    db: AsyncSession = Depends(get_db),
) -> Response:
    await professionals_service.self_delete_exception(db, user.id, exception_id)
    return Response(status_code=204)
