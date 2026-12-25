from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, Path, Query
from pydantic import BaseModel, Field
from sqlalchemy.ext.asyncio import AsyncSession

from ..db import get_db
from ..deps import get_current_user
from ..models import User
from ..services import notification_sync
from ..services import notifications as notifications_service
from ..utils import data_response, page_response

router = APIRouter(prefix="/notifications", tags=["Notifications"])


class MarkReadBatchIn(BaseModel):
    ids: list[str] = Field(default_factory=list, max_length=200)


@router.get("")
async def my_notifications(
    page: int = Query(default=1, ge=1),
    limit: int = Query(default=50, ge=1, le=100),
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    result = await notifications_service.list_notifications(
        db, user.id, page, limit
    )
    response = page_response(
        result["items"], result["page"], result["limit"], result["total"]
    )
    response["meta"]["unreadCount"] = result["unread"]
    return response


@router.post("/sync")
async def sync_notifications(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    created = await notification_sync.sync_user_notifications(db, user)
    await db.commit()
    return data_response(
        {
            "created": created,
            "unreadCount": await notifications_service.unread_count(db, user.id),
        }
    )


@router.get("/unread-count")
async def unread_count(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        {"unreadCount": await notifications_service.unread_count(db, user.id)}
    )


@router.post("/read")
async def mark_many_read(
    payload: MarkReadBatchIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await notifications_service.mark_many_read(db, user.id, payload.ids)
    )


@router.post("/read-all")
async def mark_all_read(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await notifications_service.mark_all_read(db, user.id)
    )


@router.post("/{notification_id}/read")
async def mark_read(
    notification_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await notifications_service.mark_read(db, user.id, notification_id)
    )
