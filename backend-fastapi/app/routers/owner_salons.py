from __future__ import annotations

from typing import Annotated, Optional

from fastapi import APIRouter, Depends, File, Form, Path, UploadFile
from fastapi import Response
from sqlalchemy.ext.asyncio import AsyncSession

from ..db import get_db
from ..deps import require_roles
from ..models import Role, User
from ..services import salons as salons_service
from ..services.salons import list_owner_salons
from ..subscription_deps import active_professional
from ..utils import data_response

router = APIRouter(prefix="/owner", tags=["Owner"])

owner_guard = require_roles(Role.SALON_OWNER, Role.ADMIN)


@router.get("/salons")
async def my_salons(
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    """The professional area's home: owned salons and their staff."""
    return data_response(await list_owner_salons(db, user.id))


@router.get("/salons/{salon_id}/images")
async def owner_salon_images(
    salon_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await salons_service.list_salon_images(db, user.id, salon_id)
    )


@router.post("/salons/{salon_id}/images/upload", status_code=201)
async def upload_salon_image(
    salon_id: Annotated[str, Path(min_length=1)],
    file: Annotated[UploadFile, File()],
    position: Annotated[Optional[int], Form()] = None,
    cover: Annotated[bool, Form()] = False,
    user: User = Depends(active_professional),
    db: AsyncSession = Depends(get_db),
) -> dict:
    data = await file.read()
    return data_response(
        await salons_service.save_salon_image(
            db,
            user.id,
            salon_id,
            data,
            file.content_type,
            file.filename or "photo",
            position=position,
            make_cover=cover,
        )
    )


@router.patch("/salons/{salon_id}/images/{image_id}")
async def reorder_salon_image(
    salon_id: Annotated[str, Path(min_length=1)],
    image_id: Annotated[str, Path(min_length=1)],
    payload: dict,
    user: User = Depends(active_professional),
    db: AsyncSession = Depends(get_db),
) -> dict:
    position = int(payload.get("position", 0))
    return data_response(
        await salons_service.reorder_salon_image(
            db, user.id, salon_id, image_id, max(position, 0)
        )
    )


@router.delete("/salons/{salon_id}/images/{image_id}", status_code=204)
async def delete_salon_image(
    salon_id: Annotated[str, Path(min_length=1)],
    image_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(active_professional),
    db: AsyncSession = Depends(get_db),
) -> Response:
    await salons_service.delete_salon_image(db, user.id, salon_id, image_id)
    return Response(status_code=204)
