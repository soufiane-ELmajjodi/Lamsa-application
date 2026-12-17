from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, Path, Query
from sqlalchemy.ext.asyncio import AsyncSession

from ..db import get_db
from ..deps import get_current_user, require_roles
from ..models import Role, User
from ..schemas.reviews import CreateReviewIn, ReviewListQuery
from ..services import reviews as reviews_service
from ..utils import data_response, page_response

salon_reviews_router = APIRouter(prefix="/salons", tags=["Reviews"])

client_guard = require_roles(Role.CLIENT)


@salon_reviews_router.post("/{salon_id}/reviews", status_code=201)
async def create_review(
    salon_id: Annotated[str, Path(min_length=1)],
    payload: CreateReviewIn,
    user: User = Depends(client_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await reviews_service.create_review(
            db, user.id, salon_id, payload.bookingId, payload.rating, payload.comment
        )
    )


my_reviews_router = APIRouter(prefix="/reviews", tags=["Reviews"])


@my_reviews_router.get("")
async def my_reviews(
    query: Annotated[ReviewListQuery, Query()],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    result = await reviews_service.list_client_reviews(
        db, user.id, query.page, query.limit
    )
    meta = result["meta"]
    return page_response(result["items"], meta["page"], meta["limit"], meta["total"])
