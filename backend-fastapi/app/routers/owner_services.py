from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, Path
from sqlalchemy.ext.asyncio import AsyncSession

from ..db import get_db
from ..deps import require_roles
from ..models import Role, User
from ..schemas.offerings import CreateServiceIn, ServiceStatusIn, UpdateServiceIn
from ..services import offerings as offerings_service
from ..subscription_deps import active_professional
from ..utils import data_response

router = APIRouter(prefix="/owner", tags=["Owner"])

owner_guard = require_roles(Role.SALON_OWNER, Role.ADMIN)


@router.get("/salons/{salon_id}/services")
async def owner_services(
    salon_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await offerings_service.list_owner_services(db, user, salon_id)
    )


@router.post("/salons/{salon_id}/services", status_code=201)
async def create_service(
    salon_id: Annotated[str, Path(min_length=1)],
    payload: CreateServiceIn,
    user: User = Depends(active_professional),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await offerings_service.create_service(db, user, salon_id, payload)
    )


@router.patch("/services/{service_id}")
async def update_service(
    service_id: Annotated[str, Path(min_length=1)],
    payload: UpdateServiceIn,
    user: User = Depends(active_professional),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await offerings_service.update_service(db, user, service_id, payload)
    )


@router.patch("/services/{service_id}/status")
async def set_service_status(
    service_id: Annotated[str, Path(min_length=1)],
    payload: ServiceStatusIn,
    user: User = Depends(active_professional),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await offerings_service.set_service_status(db, user, service_id, payload.isActive)
    )
